#import "../../Utils.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

// ---------------------------------------------------------------------------
// Explore default feed (For You or Not Personalized).
//
// Instagram keeps the mode in memory only: the Explore data controller's
// shouldFetchNonPersonalizedSurface flag, plus _timeOfLastNonPersonalizedFetch on
// IGExploreViewController. A cold launch starts in For You, and -viewWillAppear:
// switches back to For You once that timestamp is more than ten minutes old.
//
// The Default Feed setting picks the mode Explore starts in: For You (Instagram's
// behaviour), Not Personalized, or the mode last picked. Unless it is For You,
// the timestamp is refreshed before that ten-minute check so the mode holds, and
// Not Personalized is applied before Explore loads its first grid. Remember Last
// saves the mode whenever Explore disappears or the app goes to the background.
// Restoring only happens where Instagram offers the switch.
// ---------------------------------------------------------------------------

static NSString *const kSPKExploreFeedModeKey = @"explore_feed_mode";
static NSString *const kSPKExploreFeedModeNonPersonalized = @"non_personalized";
static NSString *const kSPKExploreFeedModeRemember = @"remember";
static NSString *const kSPKExploreSavedNonPersonalizedKey = @"explore_saved_non_personalized";
// Whether Explore last offered the mode switch on this account. The first fetch
// and the flash cache decide before Explore exists, so they rely on this.
static NSString *const kSPKExploreSwitchAvailableKey = @"explore_saved_switch_available";

// Set once a restore has been attempted in this process, so Instagram's initial
// For You state is never saved over a remembered Not Personalized mode.
// Each Explore screen gets its own restore: switching accounts builds a new one
// for the other session, and that one starts in For You again.
static char kSPKExploreRestoredKey;
static __weak UIViewController *sSPKExploreViewController;
// Set when a restore needs the grid refetched once Explore is on screen.
static BOOL sSPKExploreRefetchPending = NO;

static NSString *SPKExploreFeedMode(void) {
    return [SPKUtils getStringPref:kSPKExploreFeedModeKey] ?: @"default";
}

static BOOL SPKExploreRememberModeEnabled(void) {
    return [SPKExploreFeedMode() isEqualToString:kSPKExploreFeedModeRemember];
}

// Whether the mode should be held: Not Personalized or Remember Last.
static BOOL SPKExploreHoldsMode(void) {
    NSString *mode = SPKExploreFeedMode();
    return [mode isEqualToString:kSPKExploreFeedModeNonPersonalized] || [mode isEqualToString:kSPKExploreFeedModeRemember];
}

static BOOL SPKExploreWantsNonPersonalizedAtLaunch(void) {
    NSString *mode = SPKExploreFeedMode();
    if ([mode isEqualToString:kSPKExploreFeedModeNonPersonalized])
        return YES;
    return [mode isEqualToString:kSPKExploreFeedModeRemember] && [SPKUtils getBoolPref:kSPKExploreSavedNonPersonalizedKey];
}

// Before Explore has loaded, the decisions Instagram makes at launch are steered
// to Not Personalized when that is the mode to start in.
static BOOL SPKExploreRestored(UIViewController *explore) {
    return explore && objc_getAssociatedObject(explore, &kSPKExploreRestoredKey) != nil;
}

static BOOL SPKExploreForceNonPersonalizedEarly(void) {
    return !SPKExploreRestored(sSPKExploreViewController) && SPKExploreWantsNonPersonalizedAtLaunch() &&
           [SPKUtils getBoolPref:kSPKExploreSwitchAvailableKey];
}

static id SPKIvarObject(id object, const char *name) {
    Ivar ivar = object ? class_getInstanceVariable([object class], name) : NULL;
    return ivar ? object_getIvar(object, ivar) : nil;
}

static BOOL *SPKIvarBoolPointer(id object, const char *name) {
    Ivar ivar = object ? class_getInstanceVariable([object class], name) : NULL;
    return ivar ? (BOOL *)((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar)) : NULL;
}

static void SPKSetIvarObject(id object, const char *name, id value) {
    Ivar ivar = object ? class_getInstanceVariable([object class], name) : NULL;
    if (ivar)
        object_setIvarWithStrongDefault(object, ivar, value);
}

// Instagram's own reading of the mode, on 410 and current builds.
static BOOL SPKExploreIsNonPersonalized(UIViewController *explore) {
    SEL getter = @selector(exploreGridViewControllerShouldFetchNonPersonalizedGrid);
    return [explore respondsToSelector:getter] && ((BOOL (*)(id, SEL))objc_msgSend)(explore, getter);
}

// Whether Instagram offers the mode switch for this account.
static BOOL SPKExploreModeSwitchAvailable(UIViewController *explore) {
    BOOL *flag = SPKIvarBoolPointer(explore, "_isNonPersonalizedGridControlsEnabled");
    return flag && *flag;
}

static BOOL SPKExploreUsesSwiftDataController(id configuration) {
    SEL selector = @selector(isUsingSwiftDataController);
    return [configuration respondsToSelector:selector] && ((BOOL (*)(id, SEL))objc_msgSend)(configuration, selector);
}

static void SPKExploreSaveMode(UIViewController *explore) {
    if (!SPKExploreRestored(explore) || !SPKExploreRememberModeEnabled())
        return;
    BOOL nonPersonalized = SPKExploreIsNonPersonalized(explore);
    if ([SPKUtils getBoolPref:kSPKExploreSavedNonPersonalizedKey] != nonPersonalized)
        SPKPreferenceSetObject(@(nonPersonalized), kSPKExploreSavedNonPersonalizedKey);
}

// Sets the data controller's flag the way Instagram's switch does, plus the
// timestamp and the flash cache's hydration context it updates alongside. The
// first grid may already come from a launch prefetch or the flash cache, which
// are For You, so the grid is then refetched once Explore is on screen.
static char kSPKExploreRequestedForYouKey;

// Set when a data controller has answered For You to a grid request, so the
// grid it fetched has to be replaced once the mode is switched.
static void SPKExploreNoteForYouRequest(id dataController, BOOL nonPersonalized) {
    if (!nonPersonalized && dataController)
        objc_setAssociatedObject(dataController, &kSPKExploreRequestedForYouKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL SPKExploreTakeForYouRequest(id dataController) {
    if (!dataController || !objc_getAssociatedObject(dataController, &kSPKExploreRequestedForYouKey))
        return NO;
    objc_setAssociatedObject(dataController, &kSPKExploreRequestedForYouKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return YES;
}

static void SPKExploreApplyNonPersonalized(UIViewController *explore) {
    id configuration = SPKIvarObject(explore, "_configuration");
    BOOL fetchedForYou = NO;
    BOOL applied = NO;
    if (SPKExploreUsesSwiftDataController(configuration)) {
        id dataController = [configuration respondsToSelector:@selector(dataControllerSwift)]
                                ? ((id (*)(id, SEL))objc_msgSend)(configuration, @selector(dataControllerSwift))
                                : nil;
        fetchedForYou = SPKExploreTakeForYouRequest(dataController);
        if ([dataController respondsToSelector:@selector(setShouldFetchNonPersonalizedSurface:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(dataController, @selector(setShouldFetchNonPersonalizedSurface:), YES);
            applied = YES;
        }
    } else {
        id dataController = [configuration respondsToSelector:@selector(dataController)]
                                ? ((id (*)(id, SEL))objc_msgSend)(configuration, @selector(dataController))
                                : SPKIvarObject(configuration, "_dataController");
        if (!dataController)
            dataController = SPKIvarObject(explore, "_dataController");
        fetchedForYou = SPKExploreTakeForYouRequest(dataController);
        BOOL *flag = SPKIvarBoolPointer(dataController, "_shouldFetchNonPersonalizedSurface");
        if (flag) {
            *flag = YES;
            applied = YES;
        }
    }
    if (!applied)
        return;
    SPKSetIvarObject(explore, "_timeOfLastNonPersonalizedFetch", [NSDate date]);
    id userSession = SPKIvarObject(explore, "_userSession");
    id flashCache = [userSession respondsToSelector:@selector(exploreFlashCacheController)]
                        ? ((id (*)(id, SEL))objc_msgSend)(userSession, @selector(exploreFlashCacheController))
                        : nil;
    if ([flashCache respondsToSelector:@selector(updateHydrationContextIsNonPersonalized:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(flashCache, @selector(updateHydrationContextIsNonPersonalized:), YES);
    if (fetchedForYou)
        sSPKExploreRefetchPending = YES;
}

// `final` is the last chance in this process: the switch may only be known once
// -viewDidLoad has run, so an early attempt that cannot tell yet waits for it.
static void SPKExploreRestoreMode(UIViewController *explore, BOOL final) {
    if (!explore)
        return;
    BOOL available = SPKExploreModeSwitchAvailable(explore);
    // The switch is known once it shows up, or once -viewDidLoad has run without it.
    // Recorded even when an earlier call already finished the restore, so a launch
    // that starts in For You still learns whether the switch exists.
    if ((available || final) && [SPKUtils getBoolPref:kSPKExploreSwitchAvailableKey] != available)
        SPKPreferenceSetObject(@(available), kSPKExploreSwitchAvailableKey);
    if (SPKExploreRestored(explore))
        return;
    BOOL wanted = SPKExploreWantsNonPersonalizedAtLaunch();
    if (wanted && !available && !final)
        return;
    // Applied even when the early decisions already turned the flag on, so the
    // timestamp and the flash cache context follow.
    if (wanted && available)
        SPKExploreApplyNonPersonalized(explore);
    objc_setAssociatedObject(explore, &kSPKExploreRestoredKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void (*orig_exploreViewDidLoad)(UIViewController *, SEL);
static void spk_exploreViewDidLoad(UIViewController *self, SEL _cmd) {
    sSPKExploreViewController = self;
    SPKExploreRestoreMode(self, NO);
    orig_exploreViewDidLoad(self, _cmd);
    SPKExploreRestoreMode(self, YES);
}

static void (*orig_exploreViewWillAppear)(UIViewController *, SEL, BOOL);
static void spk_exploreViewWillAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    if (!SPKExploreRestored(self)) {
        sSPKExploreViewController = self;
        SPKExploreRestoreMode(self, YES);
    }
    // Instagram drops back to For You here once the timestamp is ten minutes old.
    if (SPKExploreHoldsMode() && SPKExploreIsNonPersonalized(self))
        SPKSetIvarObject(self, "_timeOfLastNonPersonalizedFetch", [NSDate date]);
    orig_exploreViewWillAppear(self, _cmd, animated);
}

// Instagram's own pull to refresh, for the launches where the first request went
// out as For You: the first visit on an account, before the switch is known.
static void SPKExploreRefetchGrid(UIViewController *explore) {
    id grid = SPKIvarObject(explore, "_gridViewController");
    SEL refresh = @selector(_handleRefreshControlTriggered:);
    if (SPKExploreIsNonPersonalized(explore) && [grid respondsToSelector:refresh])
        ((void (*)(id, SEL, id))objc_msgSend)(grid, refresh, SPKIvarObject(grid, "_refreshControl"));
}

static void (*orig_exploreViewDidAppear)(UIViewController *, SEL, BOOL);
static char kSPKExploreCheckedOnScreenKey;

static void spk_exploreViewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    orig_exploreViewDidAppear(self, _cmd, animated);
    // Instagram can turn the mode back to For You between the restore and the
    // first appearance, so the mode is checked again once Explore is on screen.
    if (!objc_getAssociatedObject(self, &kSPKExploreCheckedOnScreenKey)) {
        objc_setAssociatedObject(self, &kSPKExploreCheckedOnScreenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        BOOL wanted = SPKExploreWantsNonPersonalizedAtLaunch();
        BOOL np = SPKExploreIsNonPersonalized(self);
        if (wanted && !np && SPKExploreModeSwitchAvailable(self)) {
            SPKExploreApplyNonPersonalized(self);
            sSPKExploreRefetchPending = YES;
        }
    }
    if (!sSPKExploreRefetchPending)
        return;
    sSPKExploreRefetchPending = NO;
    SPKExploreRefetchGrid(self);
}

#pragma mark - Launch decisions

// The data controllers answer these when a grid request is built, the first
// time right after launch, before Explore exists.
static BOOL SPKExploreSteerFetchDecision(id dataController, SEL selector, BOOL original) {
    BOOL result = original;
    if (!original && SPKExploreForceNonPersonalizedEarly()) {
        result = YES;
        BOOL *flag = SPKIvarBoolPointer(dataController, "_shouldFetchNonPersonalizedSurface");
        if (flag)
            *flag = YES;
    }
    SPKExploreNoteForYouRequest(dataController, result);
    return result;
}

static BOOL (*orig_dcNetworkerShouldFetch)(id, SEL);
static BOOL spk_dcNetworkerShouldFetch(id self, SEL _cmd) {
    return SPKExploreSteerFetchDecision(self, _cmd, orig_dcNetworkerShouldFetch(self, _cmd));
}

static BOOL (*orig_dcTopicShouldFetch)(id, SEL);
static BOOL spk_dcTopicShouldFetch(id self, SEL _cmd) {
    return SPKExploreSteerFetchDecision(self, _cmd, orig_dcTopicShouldFetch(self, _cmd));
}

static BOOL (*orig_swiftDCNetworkerShouldFetch)(id, SEL);
static BOOL spk_swiftDCNetworkerShouldFetch(id self, SEL _cmd) {
    BOOL original = orig_swiftDCNetworkerShouldFetch(self, _cmd);
    BOOL result = SPKExploreSteerFetchDecision(self, _cmd, original);
    if (result && !original && [self respondsToSelector:@selector(setShouldFetchNonPersonalizedSurface:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setShouldFetchNonPersonalizedSurface:), YES);
    return result;
}

static BOOL (*orig_swiftDCTopicShouldFetch)(id, SEL);
static BOOL spk_swiftDCTopicShouldFetch(id self, SEL _cmd) {
    BOOL original = orig_swiftDCTopicShouldFetch(self, _cmd);
    BOOL result = SPKExploreSteerFetchDecision(self, _cmd, original);
    if (result && !original && [self respondsToSelector:@selector(setShouldFetchNonPersonalizedSurface:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setShouldFetchNonPersonalizedSurface:), YES);
    return result;
}

// The flash cache shows grid items cached from the last session the moment
// Explore opens; told Not Personalized, it keeps For You items out.
static void (*orig_flashDecideVend)(id, SEL, long long, id, id, long long, double, double, BOOL, id, id);
static void spk_flashDecideVend(id self, SEL _cmd, long long trigger, id topic, id items, long long columns, double spacing, double width,
                                BOOL nonPersonalized, id dataController, id annotate) {
    UIViewController *explore = sSPKExploreViewController;
    BOOL steer = !nonPersonalized && (SPKExploreForceNonPersonalizedEarly() || (explore && SPKExploreIsNonPersonalized(explore)));
    orig_flashDecideVend(self, _cmd, trigger, topic, items, columns, spacing, width, nonPersonalized || steer, dataController, annotate);
}

static void (*orig_flashUpdateHydration)(id, SEL, id, id, long long, double, double, BOOL);
static void spk_flashUpdateHydration(id self, SEL _cmd, id topic, id store, long long columns, double spacing, double width, BOOL nonPersonalized) {
    UIViewController *explore = sSPKExploreViewController;
    BOOL steer = !nonPersonalized && (SPKExploreForceNonPersonalizedEarly() || (explore && SPKExploreIsNonPersonalized(explore)));
    orig_flashUpdateHydration(self, _cmd, topic, store, columns, spacing, width, nonPersonalized || steer);
}

static void (*orig_exploreViewDidDisappear)(UIViewController *, SEL, BOOL);
static void spk_exploreViewDidDisappear(UIViewController *self, SEL _cmd, BOOL animated) {
    orig_exploreViewDidDisappear(self, _cmd, animated);
    SPKExploreSaveMode(self);
}

// Installed regardless of the setting: it is read on every call.
void SPKInstallExploreDefaultFeedHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class explore = SPKCachedClass("IGExploreViewController");
        if (!explore || !class_getInstanceMethod(explore, @selector(exploreGridViewControllerShouldFetchNonPersonalizedGrid)))
            return;
        MSHookMessageEx(explore, @selector(viewDidLoad), (IMP)spk_exploreViewDidLoad, (IMP *)&orig_exploreViewDidLoad);
        MSHookMessageEx(explore, @selector(viewWillAppear:), (IMP)spk_exploreViewWillAppear, (IMP *)&orig_exploreViewWillAppear);
        MSHookMessageEx(explore, @selector(viewDidAppear:), (IMP)spk_exploreViewDidAppear, (IMP *)&orig_exploreViewDidAppear);
        MSHookMessageEx(explore, @selector(viewDidDisappear:), (IMP)spk_exploreViewDidDisappear, (IMP *)&orig_exploreViewDidDisappear);
        Class dataController = SPKCachedClass("IGExploreDataController");
        if (class_getInstanceMethod(dataController, @selector(exploreNetworkerShouldFetchNonPersonalizedSurface)))
            MSHookMessageEx(dataController, @selector(exploreNetworkerShouldFetchNonPersonalizedSurface), (IMP)spk_dcNetworkerShouldFetch,
                            (IMP *)&orig_dcNetworkerShouldFetch);
        if (class_getInstanceMethod(dataController, @selector(exploreTopicDataControllerShouldFetchNonPersonalizedSurface)))
            MSHookMessageEx(dataController, @selector(exploreTopicDataControllerShouldFetchNonPersonalizedSurface), (IMP)spk_dcTopicShouldFetch,
                            (IMP *)&orig_dcTopicShouldFetch);
        // This runs at launch, and a Swift class lookup that misses is a slow search,
        // so the Swift classes are only resolved on builds whose ObjC side refers to
        // them (older builds such as 410 have neither).
        if (class_getInstanceMethod(SPKCachedClass("IGExploreViewControllerConfig"), @selector(isUsingSwiftDataController))) {
            Class swiftDataController = SPKCachedClass("_TtC21IGExploreCoreKitSwift28IGExploreDataControllerSwift");
            if (class_getInstanceMethod(swiftDataController, @selector(exploreNetworkerShouldFetchNonPersonalizedSurface)))
                MSHookMessageEx(swiftDataController, @selector(exploreNetworkerShouldFetchNonPersonalizedSurface), (IMP)spk_swiftDCNetworkerShouldFetch,
                                (IMP *)&orig_swiftDCNetworkerShouldFetch);
            if (class_getInstanceMethod(swiftDataController, @selector(exploreTopicDataControllerShouldFetchNonPersonalizedSurface)))
                MSHookMessageEx(swiftDataController, @selector(exploreTopicDataControllerShouldFetchNonPersonalizedSurface),
                                (IMP)spk_swiftDCTopicShouldFetch, (IMP *)&orig_swiftDCTopicShouldFetch);
        }
        if (class_getInstanceMethod(SPKCachedClass("IGUserSession"), @selector(exploreFlashCacheController))) {
            Class flashCache = SPKCachedClass("_TtC19IGExploreFlashCache29IGExploreFlashCacheController");
            SEL decideVend = @selector(decideVendForTrigger:topic:gridItems:columns:columnSpacing:containerWidth:isNonPersonalized:dataController:annotate:);
            if (class_getInstanceMethod(flashCache, decideVend))
                MSHookMessageEx(flashCache, decideVend, (IMP)spk_flashDecideVend, (IMP *)&orig_flashDecideVend);
            SEL hydration = @selector(updateHydrationContextForTopic:dataStore:columns:columnSpacing:containerWidth:isNonPersonalized:);
            if (class_getInstanceMethod(flashCache, hydration))
                MSHookMessageEx(flashCache, hydration, (IMP)spk_flashUpdateHydration, (IMP *)&orig_flashUpdateHydration);
        }

        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification
                                                          object:nil
                                                           queue:NSOperationQueue.mainQueue
                                                      usingBlock:^(__unused NSNotification *note) {
                                                          SPKExploreSaveMode(sSPKExploreViewController);
                                                      }];
    });
}
