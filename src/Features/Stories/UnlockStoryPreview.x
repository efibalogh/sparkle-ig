#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"

// "Story Preview" (peek a story from the long-press menu without appearing on
// the viewer list) is an Instagram Plus feature. The real story media is already
// prefetched and IG renders it for real — for non-subscribers it just builds the
// peek in "upsell" mode (blur + "Instagram Plus / Upgrade now" overlay, no video
// playback / auto-advance), and the separate "See preview" menu item opens the
// subscribe page (a dead end when sideloaded).
//
// The upsell-vs-real decision is made by IGConsumerSubsStoryPeekEligibility:
// isPeekEligible → real peek mode, isUpsellPeekEligible → upsell. Both the feed
// story-tray and DM-inbox entry points funnel through it (confirmed on-device:
// forcing isPeekEligible to YES makes the coordinator hand the peek its real
// "media" peekMode=0, and video/auto-advance/no-seen all work). The service-level
// isStoryPeeksBenefitEnabled flag is NOT consulted here, so we gate above it.
//
// Behind stories_unlock_preview we force the eligibility gate to real peek, and
// also correct the presenter itself: on 440 and earlier that means redirecting
// the DM manager's presentPeekUpsell… to presentPeek…, and on 441+ (where the
// per-surface plugins were merged into one manager that takes the decision as a
// `peekMode` argument) forcing that mode to real.
//
// These classes are Swift; their runtime names are the mangled _TtC form and do
// not exist on IG 410 (iOS 15) where Instagram Plus is absent, so %hook binds
// nothing there.

static inline BOOL SPKUnlockStoryPreviewEnabled(void) {
    return [SPKUtils getBoolPref:@"stories_unlock_preview"];
}

%group SPKUnlockStoryPreviewHooks

// Demangled: IGConsumerSubsStoryPeekEligibility.IGConsumerSubsStoryPeekEligibility
%hook _TtC34IGConsumerSubsStoryPeekEligibility34IGConsumerSubsStoryPeekEligibility

+ (BOOL)isPeekEligibleForEntryPoint:(long long)point viewModelType:(long long)type consumerSubsService:(id)service launcherSet:(id)set {
    if (SPKUnlockStoryPreviewEnabled()) {
        return YES;
    }
    return %orig;
}

+ (BOOL)isUpsellPeekEligibleForEntryPoint:(long long)point viewModelType:(long long)type consumerSubsService:(id)service launcherSet:(id)set {
    if (SPKUnlockStoryPreviewEnabled()) {
        return NO;
    }
    return %orig;
}

+ (BOOL)isAnyPeekEligibleForEntryPoint:(long long)point viewModelType:(long long)type consumerSubsService:(id)service launcherSet:(id)set {
    if (SPKUnlockStoryPreviewEnabled()) {
        return YES;
    }
    return %orig;
}

%end

// Belt-and-suspenders for the DM-inbox entry: if IG ever still routes through
// the upsell presenter, hand it the real one instead.
// Demangled: IGConsumerSubsStoryPeekDirectPlugin.IGConsumerSubsStoryPeekDirectManager
%hook _TtC35IGConsumerSubsStoryPeekDirectPlugin36IGConsumerSubsStoryPeekDirectManager
- (void)presentPeekUpsellWithSourceView:(id)view reelPK:(id)pk presenting:(id)presenting onSubscribeToInstagramPlus:(id)onSubscribe onViewProfile:(id)onViewProfile {
    if (SPKUnlockStoryPreviewEnabled()) {
        SPKLog(@"Peek", @"[Sparkle] DM peek upsell intercepted, showing real preview");
        [self presentPeekWithSourceView:view reelPK:pk presenting:presenting onTapToOpenStory:nil onViewProfile:onViewProfile];
        return;
    }
    %orig(view, pk, presenting, onSubscribe, onViewProfile);
}
%end

%end

// IG 441 replaced the per-surface Direct/Profile plugins with one manager, and
// dropped the separate upsell presenter: the real-vs-upsell choice now rides in
// `peekMode` on a single entry point (1 = upsell, 0 = real).
//
// This is not belt-and-suspenders on 441 — device logs show both entry points
// arriving with mode 1 even while the eligibility gate above is forced, so this
// is what actually unlocks the peek there. Only installed on 441-446, where the
// mode is still an integer.
%group SPKUnlockStoryPreviewIntegerModeHooks

// Demangled: IGConsumerSubsStoryPeekPlugin.IGConsumerSubsStoryPeekManager
%hook _TtC29IGConsumerSubsStoryPeekPlugin30IGConsumerSubsStoryPeekManager

- (void)presentPeekWithReelPK:(id)pk source:(id)source pogPosition:(long long)position peekMode:(long long)mode context:(id)context actions:(id)actions presenting:(id)presenting {
    if (SPKUnlockStoryPreviewEnabled() && mode != 0) {
        SPKLog(@"Peek", @"[Sparkle] peek mode %lld forced to real (reelPK)", mode);
        mode = 0;
    }
    %orig(pk, source, position, mode, context, actions, presenting);
}

- (void)presentPeekWithViewModel:(id)model source:(id)source pogPosition:(long long)position peekMode:(long long)mode context:(id)context actions:(id)actions presenting:(id)presenting {
    if (SPKUnlockStoryPreviewEnabled() && mode != 0) {
        SPKLog(@"Peek", @"[Sparkle] peek mode %lld forced to real (viewModel)", mode);
        mode = 0;
    }
    %orig(model, source, position, mode, context, actions, presenting);
}

%end

%end

// IG 447 boxed `peekMode` into an IGConsumerSubsStoryPeekModeObjc instance, so the
// integer force above would hand IG a nil mode and crash. Every entry point now
// receives a mode object instead: the feed tray asks the mode resolver, the
// DM/profile paths go through the manager, and all of them end at the
// coordinator. Replace whatever mode arrives with the standard real peek. The
// wrapped Swift enum is not readable from Obj-C, so upsell and first-run
// education are not told apart; both become the real peek.
static Class SPKStoryPeekModeClass(void) {
    return SPKCachedClass("_TtC31IGConsumerSubsStoryPeekManaging31IGConsumerSubsStoryPeekModeObjc");
}

// Demangled: IGConsumerSubsStoryPeekManaging.IGConsumerSubsStoryPeekEligibilityDecision
static Class SPKStoryPeekDecisionClass(void) {
    Class cls = SPKCachedClass("_TtC31IGConsumerSubsStoryPeekManaging42IGConsumerSubsStoryPeekEligibilityDecision");
    return [cls instancesRespondToSelector:@selector(initWithIsPeekEligible:isUpsellEligible:)] ? cls : Nil;
}

static id SPKRealStoryPeekMode(id mode, NSString *site) {
    if (!mode || !SPKUnlockStoryPreviewEnabled())
        return mode;
    Class modeClass = SPKStoryPeekModeClass();
    if (!modeClass || ![mode isKindOfClass:modeClass] || ![modeClass respondsToSelector:@selector(peek)])
        return mode;
    id real = [modeClass peek];
    if (!real)
        return mode;
    if (site)
        SPKLog(@"Peek", @"[Sparkle] peek mode %@ forced to real (%@)", mode, site);
    return real;
}

// Whether a tray ring is one Instagram itself would peek: somebody else's ordinary
// story. The kinds (0 and 4) are the ones its own eligibility check accepts; live,
// suggested and resurfaced rings have other kinds. Anything unreadable is refused,
// which leaves Instagram's regular long-press menu in place.
static BOOL SPKStoryTrayItemSupportsPeek(id model) {
    NSString *refusal = nil;
    Class modelClass = objc_getClass("IGStoryTrayViewModel");
    if (!modelClass || ![model isKindOfClass:modelClass]) {
        refusal = [NSString stringWithFormat:@"unexpected model %@", NSStringFromClass([model class])];
    } else {
        @try {
            IGStoryTrayViewModel *item = model;
            // "type" is resolved dynamically rather than declared, hence KVC.
            NSNumber *type = [model valueForKey:@"type"];
            NSString *pk = item.pk;
            if (![item respondsToSelector:@selector(isCurrentUserReel)] || item.isCurrentUserReel)
                refusal = @"own story";
            else if (![pk isKindOfClass:[NSString class]] || pk.length == 0 || [pk hasPrefix:@"highlight"])
                refusal = @"not a user's story";
            else if (![type isKindOfClass:[NSNumber class]] || (type.integerValue != 0 && type.integerValue != 4))
                refusal = [NSString stringWithFormat:@"ring kind %@", type];
        } @catch (NSException *exception) {
            refusal = [NSString stringWithFormat:@"unreadable (%@)", exception.reason];
        }
    }
    if (refusal)
        SPKLog(@"Peek", @"[Sparkle] keeping the regular menu: %@", refusal);
    return refusal == nil;
}

typedef _TtC26IGStoryTrayControllerSwift27IGStoryTrayController_swift SPKSwiftStoryTray;
typedef _TtC23IGConsumerSubsStoryPeek34IGConsumerSubsStoryPeekCoordinator SPKStoryPeekCoordinator;

// The tray's own peek coordinator, created the way the tray creates it on first use.
// It is stored back in the tray, which is its delegate and answers its menu actions.
static SPKStoryPeekCoordinator *SPKSwiftTrayPeekCoordinator(SPKSwiftStoryTray *tray, id dataController) {
    static const char *const kCoordinatorIvar = "storyPeekCoordinator";
    Class coordinatorClass = objc_getClass("_TtC23IGConsumerSubsStoryPeek34IGConsumerSubsStoryPeekCoordinator");
    if (!coordinatorClass || !class_getInstanceVariable(object_getClass(tray), kCoordinatorIvar))
        return nil;

    id existing = [SPKUtils getIvarForObj:tray name:kCoordinatorIvar];
    if (existing)
        return [existing isKindOfClass:coordinatorClass] ? existing : nil;

    Ivar entryPointIvar = class_getInstanceVariable(object_getClass(tray), "entryPoint");
    id session = [SPKUtils getIvarForObj:tray name:"userSession"];
    if (!entryPointIvar || !session ||
        ![coordinatorClass respondsToSelector:@selector(forStoryTrayWithUserSession:dataController:entryPoint:prefetcherDataSource:)])
        return nil;
    long long entryPoint = *(long long *)((uint8_t *)(__bridge void *)tray + ivar_getOffset(entryPointIvar));

    // Only lets the peek reuse stories the tray already prefetched; optional.
    id context = [SPKUtils getIvarForObj:tray name:"$__lazy_storage_$_controllerContext"];
    id prefetched = [context respondsToSelector:@selector(storyPeekPrefetcherDataSource)] ? [context storyPeekPrefetcherDataSource] : nil;

    SPKStoryPeekCoordinator *coordinator = [coordinatorClass forStoryTrayWithUserSession:session
                                                                          dataController:dataController
                                                                              entryPoint:entryPoint
                                                                    prefetcherDataSource:prefetched];
    if (!coordinator)
        return nil;
    coordinator.delegate = tray;
    [SPKUtils setIvarForObj:tray name:kCoordinatorIvar value:coordinator];
    SPKLog(@"Peek", @"[Sparkle] created the tray's peek coordinator (entry point %lld, prefetch source %d)", entryPoint, prefetched != nil);
    return coordinator;
}

// Set while a peek that could not be shown hands the long press back to Instagram.
static BOOL sSPKStoryPeekFallingBack = NO;

static BOOL SPKPresentSwiftTrayPeek(SPKSwiftStoryTray *tray, id sectionController, UIView *cell) {
    id model = [cell respondsToSelector:@selector(model)] ? [(id)cell performSelector:@selector(model)] : nil;
    if (!SPKStoryTrayItemSupportsPeek(model))
        return NO;

    Class modeClass = SPKStoryPeekModeClass();
    id mode = [modeClass respondsToSelector:@selector(peek)] ? [modeClass peek] : nil;
    UIViewController *presenter = [SPKUtils nearestViewControllerForView:cell];
    id dataController = [SPKUtils getIvarForObj:tray name:"dataController"];
    SPKStoryPeekCoordinator *coordinator = dataController ? SPKSwiftTrayPeekCoordinator(tray, dataController) : nil;
    SEL launch = @selector(launchPeekViewControllerBelow:viewModel:story:peekMode:pogPosition:from:gesture:abortedPeekHandler:);
    if (!mode || !presenter || ![coordinator respondsToSelector:launch]) {
        SPKLog(@"Peek", @"[Sparkle] cannot peek from the tray: mode %d, presenter %d, data %d, coordinator %d",
               mode != nil, presenter != nil, dataController != nil, coordinator != nil);
        return NO;
    }
    if (coordinator.isPeekActive)
        return YES;

    NSString *pk = [((IGStoryTrayViewModel *)model).pk copy];
    id session = [SPKUtils getIvarForObj:tray name:"userSession"];
    IGStoryMap *storyMap = [session respondsToSelector:@selector(storyMap)] ? [session performSelector:@selector(storyMap)] : nil;
    id story = [storyMap respondsToSelector:@selector(storyReelWithPK:)] ? [storyMap storyReelWithPK:pk] : nil;
    if (!story) {
        SPKLog(@"Peek", @"[Sparkle] keeping the regular menu: story not loaded (story map %d)", storyMap != nil);
        return NO;
    }
    IGListAdapter *adapter = [tray respondsToSelector:@selector(listAdapter)] ? tray.listAdapter : nil;
    long long position = [adapter respondsToSelector:@selector(sectionForSectionController:)] ? [adapter sectionForSectionController:sectionController] : 0;

    __weak SPKSwiftStoryTray *weakTray = tray;
    __weak id weakSection = sectionController;
    __weak UIView *weakCell = cell;
    SPKLog(@"Peek", @"[Sparkle] showing the real peek from the tray (position %lld)", position);
    [coordinator launchPeekViewControllerBelow:^UIView * {
        // The tray can reload under the peek, so find the ring again every time.
        SPKSwiftStoryTray *strongTray = weakTray;
        UIView *ring = [strongTray respondsToSelector:@selector(storyCellForReelPK:)] ? [strongTray storyCellForReelPK:pk] : nil;
        return ring ?: weakCell;
    }
                                     viewModel:model
                                         story:story
                                      peekMode:mode
                                   pogPosition:position
                                          from:presenter
                                       gesture:1
                            abortedPeekHandler:^{
                                SPKSwiftStoryTray *strongTray = weakTray;
                                id strongSection = weakSection;
                                UIView *strongCell = weakCell;
                                SPKLog(@"Peek", @"[Sparkle] peek could not be shown, opening the regular menu");
                                if (!strongTray || !strongSection || !strongCell)
                                    return;
                                sSPKStoryPeekFallingBack = YES;
                                [strongTray traySectionController:strongSection didLongPressCell:strongCell];
                                sSPKStoryPeekFallingBack = NO;
                            }];
    return YES;
}

%group SPKUnlockStoryPreviewObjectModeHooks

// Demangled: IGConsumerSubsStoryPeekPlugin.IGConsumerSubsStoryPeekManager
%hook _TtC29IGConsumerSubsStoryPeekPlugin30IGConsumerSubsStoryPeekManager

- (void)presentPeekWithReelPK:(id)pk source:(id)source pogPosition:(long long)position peekMode:(id)mode context:(id)context actions:(id)actions presenting:(id)presenting {
    %orig(pk, source, position, SPKRealStoryPeekMode(mode, @"reelPK"), context, actions, presenting);
}

- (void)presentPeekWithViewModel:(id)model source:(id)source pogPosition:(long long)position peekMode:(id)mode context:(id)context actions:(id)actions presenting:(id)presenting {
    %orig(model, source, position, SPKRealStoryPeekMode(mode, @"viewModel"), context, actions, presenting);
}

%end

// Demangled: IGConsumerSubsStoryPeek.IGConsumerSubsStoryPeekModeResolver
// Feed story tray. A nil result means IG will not peek at all for this gesture. A
// long press gets nil as soon as the account is neither subscribed nor offered the
// upsell (a server decision), and the tray then falls back to its old action sheet,
// so an eligible ring is given the real peek there. A tap is never turned into one.
%hook _TtC23IGConsumerSubsStoryPeek35IGConsumerSubsStoryPeekModeResolver

+ (id)longPressModeForEntryPoint:(long long)point viewModel:(id)model userSession:(id)session {
    id mode = %orig;
    if (mode || !SPKUnlockStoryPreviewEnabled() || !SPKStoryTrayItemSupportsPeek(model))
        return SPKRealStoryPeekMode(mode, @"resolver long press");
    Class modeClass = SPKStoryPeekModeClass();
    if (![modeClass respondsToSelector:@selector(peek)])
        return nil;
    SPKLog(@"Peek", @"[Sparkle] no peek offered at entry point %lld, showing the real one", point);
    return [modeClass peek];
}

+ (id)tapModeForEntryPoint:(long long)point viewModel:(id)model userSession:(id)session {
    return SPKRealStoryPeekMode(%orig, @"resolver tap");
}

// IG 448 added the tray position to the tap resolver.
+ (id)tapModeForEntryPoint:(long long)point viewModel:(id)model pogPosition:(long long)position userSession:(id)session {
    return SPKRealStoryPeekMode(%orig, @"resolver tap");
}

%end

// Demangled: IGStoryTrayControllerSwift.IGStoryTrayController_swift
// Swift twin of the story tray, handed to some accounts by a server experiment. It
// asks the mode resolver and launches the coordinator through direct Swift calls, so
// none of the hooks around here see it. The long press itself still arrives through
// Obj-C: show the real peek from there and skip Instagram's own decision.
%hook _TtC26IGStoryTrayControllerSwift27IGStoryTrayController_swift

- (void)traySectionController:(id)controller didLongPressCell:(id)cell {
    if (!sSPKStoryPeekFallingBack && SPKUnlockStoryPreviewEnabled() && [cell isKindOfClass:[UIView class]] &&
        SPKPresentSwiftTrayPeek((SPKSwiftStoryTray *)self, controller, cell))
        return;
    %orig;
}

%end

// Demangled: IGFeedItemHeaderControllerStoryPeek.IGConsumerSubsStoryPeekFeedPostHeaderPresenter
// Feed, explore and reels post headers (IG 448). The long-press arbiter only claims
// the gesture when this returns a decision; for accounts IG no longer offers the
// peek to it returns nil and the avatar long press does nothing. The eligibility
// class methods above are called from Swift on this path, so they never see it.
%hook _TtC35IGFeedItemHeaderControllerStoryPeek46IGConsumerSubsStoryPeekFeedPostHeaderPresenter

- (id)evaluateEligibilityWithReelViewModel:(id)model userSession:(id)session {
    id decision = %orig;
    if (!model || !SPKUnlockStoryPreviewEnabled())
        return decision;
    Class decisionClass = SPKStoryPeekDecisionClass();
    if (!decisionClass)
        return decision;
    if ([decision isKindOfClass:decisionClass] && [decision isPeekEligible])
        return decision;
    return [(_TtC31IGConsumerSubsStoryPeekManaging42IGConsumerSubsStoryPeekEligibilityDecision *)[decisionClass alloc] initWithIsPeekEligible:YES isUpsellEligible:NO];
}

%end

// Demangled: IGConsumerSubsStoryPeek.IGConsumerSubsStoryPeekCoordinator
// Catch-all for entry points not hooked above. Every known path has already been
// forced by the time it gets here, so this site does not log.
%hook _TtC23IGConsumerSubsStoryPeek34IGConsumerSubsStoryPeekCoordinator

- (void)launchPeekViewControllerBelow:(id)below viewModel:(id)model story:(id)story peekMode:(id)mode pogPosition:(long long)position from:(id)from gesture:(long long)gesture abortedPeekHandler:(id)handler {
    %orig(below, model, story, SPKRealStoryPeekMode(mode, nil), position, from, gesture, handler);
}

%end

%end

// MARK: - Keeping the peek private

// Closing a real peek tells the server which items were looked at, and each item also
// produces an analytics event. Both are tied to the account, so either one shows a
// peek on an account without the subscription.
%group SPKStoryPeekReportingHooks

// Only the peek screen builds this request. Every later step is a message to the
// returned builder, so with nil nothing is sent.
%hook IGStoriesMarkPeekedMutationBuilder

+ (id)builderWithMediaIds:(id)ids {
    if (SPKUnlockStoryPreviewEnabled()) {
        SPKLog(@"Peek", @"[Sparkle] peek not reported to the server");
        return nil;
    }
    return %orig;
}

%end

// Every analytics event passes through here, so compare the name before anything else.
%hook FBAnalyticsCoreLogger

- (void)_captureAnalyticsEvent:(id)event {
    if ([event respondsToSelector:@selector(eventName)] &&
        [[(FBAnalyticsEvent *)event eventName] isEqualToString:@"instagram_media_peek_thumbnail_impression"] &&
        SPKUnlockStoryPreviewEnabled()) {
        SPKLog(@"Peek", @"[Sparkle] peek analytics event dropped");
        return;
    }
    %orig;
}

%end

%end

// MARK: - Offering the peek everywhere

typedef struct {
    uint32_t index;
    SPKMobileConfigParamType type;
    long long value;
} SPKStoryPeekFlag;

static NSUInteger SPKStoryPeekForceFlags(uint32_t config, const SPKStoryPeekFlag *flags, size_t count) {
    SPKMobileConfigParamSpec specs[count];
    unsigned long long params[count];
    for (size_t i = 0; i < count; i++)
        specs[i] = (SPKMobileConfigParamSpec){flags[i].index, flags[i].type};
    NSUInteger found = SPKMobileConfigResolveAvailableParams(config, specs, count, params);
    for (size_t i = 0; i < count; i++) {
        if (flags[i].type == SPKMobileConfigParamTypeInt)
            SPKMobileConfigOverrideInt(params[i], @"stories_unlock_preview", flags[i].value);
        else
            SPKMobileConfigOverrideBool(params[i], @"stories_unlock_preview", flags[i].value != 0);
    }
    return found;
}

// Profiles, posts, reels, comments, search, activity, chats and viewer lists all
// decide in Swift whether to peek, out of reach of the hooks above. An account with
// neither the subscription nor the upsell is turned away there and nothing appears.
// That decision is made of flags, read again on every long press: answer them so the
// upsell is always offered, and the mode hooks turn it into the real peek.
static void SPKStoryPeekOfferEverywhere(void) {
    const SPKMobileConfigParamType kBool = SPKMobileConfigParamTypeBool;
    const SPKMobileConfigParamType kInt = SPKMobileConfigParamTypeInt;

    // Surfaces marked as migrated ask Instagram's server whether to offer the upsell.
    // Unmarked, they fall back to the local switches below.
    const SPKStoryPeekFlag migrated[] = {
        {12, kBool, NO}, // chats list
        {14, kBool, NO}, // profile
        {15, kBool, NO}, // story tray
        {26, kBool, NO}, // comments
        {27, kBool, NO}, // post header
        {28, kBool, NO}, // reels
        {29, kBool, NO}, // search
        {30, kBool, NO}, // viewer list
        {34, kBool, NO}, // chat header
    };
    const SPKStoryPeekFlag surfaces[] = {
        {16, kBool, YES}, // upsell allowed at all
        {21, kBool, YES}, // profile
        {23, kBool, YES}, // chats list, peek
        {24, kBool, YES}, // chats list, upsell
        {28, kBool, YES}, // reels
        {30, kBool, YES}, // search
        {32, kBool, YES}, // post header
        {34, kBool, YES}, // comments
        {36, kBool, YES}, // viewer list
        {38, kBool, YES}, // chat header
        {39, kBool, YES}, // activity, peek
        {40, kBool, YES}, // activity, upsell
        // Offers made on a tap would come out as a peek where the story should open.
        {48, kBool, NO}, // one-tap upsell
        {56, kBool, NO}, // free peek introduction
        // How often the upsell may appear; 0 is no limit.
        {20, kInt, 0}, // profile, total
        {22, kInt, 0}, // chats list, total
        {57, kInt, 0}, // profile, cooldown
    };
    // Switches that turn the upsell off again per surface (IG 458).
    const SPKStoryPeekFlag pacing[] = {
        {0, kBool, NO}, // comments
        {1, kBool, NO}, // chat header
        {2, kBool, NO}, // post header
        {3, kBool, NO}, // reels
    };

    NSUInteger migratedFound = SPKStoryPeekForceFlags(127366, migrated, sizeof(migrated) / sizeof(migrated[0]));
    NSUInteger surfacesFound = SPKStoryPeekForceFlags(106699, surfaces, sizeof(surfaces) / sizeof(surfaces[0]));
    NSUInteger pacingFound = SPKStoryPeekForceFlags(164006, pacing, sizeof(pacing) / sizeof(pacing[0]));
    SPKLog(@"Peek", @"[Sparkle] peek flags forced: %lu server, %lu surface, %lu pacing", (unsigned long)migratedFound,
           (unsigned long)surfacesFound, (unsigned long)pacingFound);
}

void SPKInstallUnlockStoryPreviewHooksIfEnabled(void) {
    if (!SPKUnlockStoryPreviewEnabled()) {
        SPKLog(@"Peek", @"[Sparkle] story peek hooks not installed: the setting is off at launch");
        return;
    }

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKUnlockStoryPreviewHooks);
        // The peek screen itself; absent on builds without Instagram Plus.
        if (objc_getClass("_TtC23IGConsumerSubsStoryPeek37IGConsumerSubsStoryPeekViewController"))
            %init(SPKStoryPeekReportingHooks);
        // The mode wrapper class only exists once `peekMode` became an object.
        if (SPKStoryPeekModeClass()) {
            %init(SPKUnlockStoryPreviewObjectModeHooks);
            // Only with the hooks that turn an upsell into the real peek in place.
            SPKStoryPeekOfferEverywhere();
            SPKLog(@"Peek", @"[Sparkle] story peek hooks installed, swift tray %d",
                   objc_getClass("_TtC26IGStoryTrayControllerSwift27IGStoryTrayController_swift") != Nil);
        } else {
            %init(SPKUnlockStoryPreviewIntegerModeHooks);
        }
    });
}
