#import "JustWatchedButton.h"

#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "../../Shared/Account/SPKAccountManager.h"
#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"
#import "../../Shared/UI/SPKNotificationCenter.h"
#import "../../Shared/i18n/SPKStrings.h"
#import "../../Utils.h"

// * Jump to just watched reel
// Instagram ships a "Just watched" button for a profile's Reels tab that seeks
// the grid to the reel the profile was opened from, gated by one MobileConfig
// bool. 410.1.0 has an older button that only works with a grid position from the
// server, so the feature is not offered there.

static NSString *const kSPKJustWatchedPrefKey = @"profile_just_watched_button";

static uint32_t const kSPKJustWatchedConfig = 145646;

static unsigned long long sSPKJustWatchedParam;

BOOL SPKProfileJustWatchedButtonIsAvailable(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKMobileConfigParamSpec const spec = {0, SPKMobileConfigParamTypeBool};
        SPKMobileConfigResolveParams(kSPKJustWatchedConfig, &spec, 1, &sSPKJustWatchedParam);
        if (!sSPKJustWatchedParam)
            SPKLog(@"JustWatched", @"No config resolved; leaving the Reels tab to Instagram");
    });
    return sSPKJustWatchedParam != 0;
}

// MARK: - Arming the button

static BOOL SPKJustWatchedBoolIvar(id object, const char *name) {
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    return ivar ? *((BOOL *)((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar))) : NO;
}

// Accounts whose server sends the reel, by user PK. Kept apart from the setting,
// since it describes the account even while settings are shared between accounts.
static NSString *const kSPKJustWatchedServerAccountsKey = @"profile_just_watched_server_accounts";

BOOL SPKProfileJustWatchedButtonIsProvidedByInstagram(void) {
    NSString *pk = [SPKAccountManager currentAccountPK];
    return pk.length > 0 &&
           [[[NSUserDefaults standardUserDefaults] stringArrayForKey:kSPKJustWatchedServerAccountsKey] containsObject:pk];
}

static void SPKJustWatchedRecordServerAccount(BOOL provided) {
    NSString *pk = [SPKAccountManager currentAccountPK];
    if (pk.length == 0 || provided == SPKProfileJustWatchedButtonIsProvidedByInstagram())
        return;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableArray<NSString *> *accounts =
        [([defaults stringArrayForKey:kSPKJustWatchedServerAccountsKey] ?: @[]) mutableCopy];
    if (provided)
        [accounts addObject:pk];
    else
        [accounts removeObject:pk];
    [defaults setObject:accounts forKey:kSPKJustWatchedServerAccountsKey];
}

// Set on a profile whose reel the server named itself: the account has the real
// button, whose tap jumps straight to the reel, so Sparkle leaves it alone.
static char kSPKJustWatchedServerSentKey;
// Same, for the profile whose button was last armed or tapped. Main thread only.
static BOOL sSPKJustWatchedServerSent;

static BOOL SPKJustWatchedServerSent(id controller) {
    return [objc_getAssociatedObject(controller, &kSPKJustWatchedServerSentKey) boolValue];
}

// The profile arms its button only when the response's mediaID equals the reel
// it was opened from, and the server leaves that out for accounts outside the
// rollout. The profile already has the reel's ID, so fill it in. Instagram still
// rejects a reel by someone else, a deleted one and an archived one.
// Returns whether it did.
static BOOL SPKJustWatchedFillMediaID(id controller, id response) {
    if (SPKJustWatchedBoolIvar(controller, "_justWatchedIsOnTab"))
        return NO;
    Class responseClass = objc_getClass("IGFeedNetworkSourceCommonResponse");
    if (!responseClass || ![response isKindOfClass:responseClass])
        return NO;
    id source = [SPKUtils getIvarForObj:controller name:"_sourceMediaPk"];
    Ivar ivar = class_getInstanceVariable(responseClass, "_mediaID");
    if (!ivar || ![source isKindOfClass:[NSString class]] || [source length] == 0)
        return NO;
    id mediaID = object_getIvar(response, ivar);
    if ([mediaID isKindOfClass:[NSString class]] && [mediaID isEqualToString:source]) {
        SPKLog(@"JustWatched", @"Server sent the reel; leaving the button to Instagram");
        objc_setAssociatedObject(controller, &kSPKJustWatchedServerSentKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        sSPKJustWatchedServerSent = YES;
        SPKJustWatchedRecordServerAccount(YES);
        return NO;
    }
    if (![SPKUtils getBoolPref:kSPKJustWatchedPrefKey])
        return NO;
    sSPKJustWatchedServerSent = NO;
    SPKLog(@"JustWatched", @"Server mediaID=%@, using %@", mediaID, source);
    object_setIvarWithStrongDefault(response, ivar, [source copy]);
    return YES;
}

// MARK: - Seeking

// For a reel that is not loaded yet Instagram requests the page around it. The
// server ignores that request outside the rollout and answers with the first
// page, so the tap only refreshes the grid. Load further pages until the reel
// is in the grid instead, then let Instagram's own tap scroll to it.

static NSInteger const kSPKJustWatchedMaxPages = 40;
// The first pages load back to back. After those, seconds between pages, plus up
// to as much again, to keep a long seek to a scrolling pace.
static NSInteger const kSPKJustWatchedFastPages = 6;
static NSTimeInterval const kSPKJustWatchedPageDelay = 0.3;
// Instagram applies one page in several parts, and between them the feed reads
// as idle with nothing more to load. Only believe that after this many polls.
static NSInteger const kSPKJustWatchedSettlePolls = 20;

@interface SPKJustWatchedSeek : NSObject
@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, strong) id feed;
@property (nonatomic, copy) NSString *mediaPK;
@property (nonatomic) NSUInteger seenPosts;
@property (nonatomic) NSInteger pages;
@property (nonatomic) NSInteger idlePolls;
@property (nonatomic) NSInteger waits;
@property (nonatomic) CFTimeInterval nextFetchTime;
@property (nonatomic) BOOL fetching;
@end

@implementation SPKJustWatchedSeek
@end

// One seek at a time, main thread only.
static SPKJustWatchedSeek *sSPKJustWatchedSeek;

static void (*orig_justWatchedCTATapped)(id, SEL);
static void SPKJustWatchedStep(SPKJustWatchedSeek *seek);

static NSString *SPKJustWatchedBarePK(id value) {
    return [value isKindOfClass:[NSString class]] ? [value componentsSeparatedByString:@"_"].firstObject : nil;
}

static NSString *SPKJustWatchedPostPK(id post) {
    if (![post respondsToSelector:@selector(pk)])
        return nil;
    return SPKJustWatchedBarePK(((id (*)(id, SEL))objc_msgSend)(post, @selector(pk)));
}

static NSArray *SPKJustWatchedPosts(id feed) {
    id posts = [feed respondsToSelector:@selector(posts)] ? ((id (*)(id, SEL))objc_msgSend)(feed, @selector(posts)) : nil;
    return [posts isKindOfClass:[NSArray class]] ? posts : @[];
}

static BOOL SPKJustWatchedFeedFlag(id feed, SEL selector) {
    return [feed respondsToSelector:selector] && ((BOOL (*)(id, SEL))objc_msgSend)(feed, selector);
}

static id SPKJustWatchedFindPost(NSArray *posts, NSString *mediaPK) {
    for (id post in posts) {
        if ([SPKJustWatchedPostPK(post) isEqualToString:mediaPK])
            return post;
    }
    return nil;
}

static BOOL SPKJustWatchedGridShowsPost(id controller, id post) {
    id grid = [SPKUtils getIvarForObj:controller name:"_gridVideoViewController"];
    id adapter = [grid respondsToSelector:@selector(adapter)] ? ((id (*)(id, SEL))objc_msgSend)(grid, @selector(adapter)) : nil;
    if (![adapter respondsToSelector:@selector(sectionForObject:)])
        return NO;
    return ((NSInteger (*)(id, SEL, id))objc_msgSend)(adapter, @selector(sectionForObject:), post) != NSNotFound;
}

static void SPKJustWatchedSetLoading(id controller, BOOL loading) {
    id button = [SPKUtils getIvarForObj:controller name:"_justWatchedButton"];
    if ([button respondsToSelector:@selector(setIsLoading:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(button, @selector(setIsLoading:), loading);
}

static void SPKJustWatchedFinish(SPKJustWatchedSeek *seek, NSString *failure) {
    if (sSPKJustWatchedSeek != seek)
        return;
    sSPKJustWatchedSeek = nil;
    SPKJustWatchedSetLoading(seek.controller, NO);
    SPKLog(@"JustWatched", @"Seek ended after %ld pages, %lu reels: %@", (long)seek.pages,
           (unsigned long)seek.seenPosts, failure ?: @"done");
    if (failure)
        SPKNotify(kSPKNotificationProfileJustWatched, failure, nil, @"error", SPKNotificationToneError);
}

static void SPKJustWatchedStepAfter(SPKJustWatchedSeek *seek, NSTimeInterval delay) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SPKJustWatchedStep(seek);
    });
}

// YES while the feed may still be between two parts of a page.
static BOOL SPKJustWatchedWaitToSettle(SPKJustWatchedSeek *seek) {
    if (++seek.idlePolls > kSPKJustWatchedSettlePolls)
        return NO;
    SPKJustWatchedStepAfter(seek, 0.1);
    return YES;
}

static void SPKJustWatchedStep(SPKJustWatchedSeek *seek) {
    if (sSPKJustWatchedSeek != seek)
        return;
    UIViewController *controller = seek.controller;
    // Left the profile or switched the sort: drop it silently.
    if (!controller.viewIfLoaded.window || [SPKUtils getIvarForObj:controller name:"_videoFeed"] != seek.feed) {
        SPKJustWatchedFinish(seek, nil);
        return;
    }

    NSArray *posts = SPKJustWatchedPosts(seek.feed);
    BOOL loading = SPKJustWatchedFeedFlag(seek.feed, @selector(isLoading)) ||
                   SPKJustWatchedFeedFlag(seek.feed, @selector(isUpdatingPosts));
    id post = SPKJustWatchedFindPost(posts, seek.mediaPK);
    if (post || loading) {
        // The grid applies new posts a moment after the feed has them, and a tap
        // before that would send Instagram's own request.
        if (post && !loading && SPKJustWatchedGridShowsPost(controller, post)) {
            seek.seenPosts = posts.count;
            SPKJustWatchedFinish(seek, nil);
            orig_justWatchedCTATapped(controller, NSSelectorFromString(@"_justWatchedCTATapped"));
            return;
        }
        if (++seek.waits > 150)
            SPKJustWatchedFinish(seek, SPKL(@"PROFILE_TABS_JUST_WATCHED_LOAD_FAILED_TOAST"));
        else
            SPKJustWatchedStepAfter(seek, 0.1);
        return;
    }

    seek.waits = 0;
    if (seek.fetching) {
        BOOL grew = posts.count > seek.seenPosts;
        if (!grew && SPKJustWatchedWaitToSettle(seek))
            return;
        seek.fetching = NO;
        seek.idlePolls = 0;
        SPKLog(@"JustWatched", @"Page %ld: %lu reels (+%ld)", (long)seek.pages, (unsigned long)posts.count,
               (long)posts.count - (long)seek.seenPosts);
        if (!grew) {
            SPKJustWatchedFinish(seek, SPKL(@"PROFILE_TABS_JUST_WATCHED_LOAD_FAILED_TOAST"));
            return;
        }
        if (seek.pages >= kSPKJustWatchedFastPages)
            seek.nextFetchTime =
                CACurrentMediaTime() + kSPKJustWatchedPageDelay * (1 + arc4random_uniform(1001) / 1000.0);
    }
    seek.seenPosts = posts.count;

    if (seek.pages >= kSPKJustWatchedMaxPages) {
        SPKJustWatchedFinish(seek, SPKL(@"PROFILE_TABS_JUST_WATCHED_NOT_FOUND_TOAST"));
        return;
    }
    if (!SPKJustWatchedFeedFlag(seek.feed, @selector(moreAvailable))) {
        if (!SPKJustWatchedWaitToSettle(seek))
            SPKJustWatchedFinish(seek, SPKL(@"PROFILE_TABS_JUST_WATCHED_NOT_FOUND_TOAST"));
        return;
    }
    CFTimeInterval pause = seek.nextFetchTime - CACurrentMediaTime();
    if (pause > 0) {
        SPKJustWatchedStepAfter(seek, pause);
        return;
    }
    seek.fetching = YES;
    if (!SPKJustWatchedFeedFlag(seek.feed, @selector(fetchMoreItems))) {
        seek.fetching = NO;
        if (!SPKJustWatchedWaitToSettle(seek))
            SPKJustWatchedFinish(seek, SPKL(@"PROFILE_TABS_JUST_WATCHED_LOAD_FAILED_TOAST"));
        return;
    }
    seek.pages++;
    seek.idlePolls = 0;
    SPKJustWatchedStepAfter(seek, 0.1);
}

static void hook_justWatchedCTATapped(UIViewController *self, SEL _cmd) {
    SPKJustWatchedSeek *running = sSPKJustWatchedSeek;
    if (running) {
        SPKJustWatchedFinish(running, nil);
        // A second tap cancels.
        if (running.controller == self)
            return;
    }
    id feed = [SPKUtils getIvarForObj:self name:"_videoFeed"];
    NSString *mediaPK = SPKJustWatchedBarePK([SPKUtils getIvarForObj:self name:"_sourceMediaPk"]);
    sSPKJustWatchedServerSent = SPKJustWatchedServerSent(self);
    if (![SPKUtils getBoolPref:kSPKJustWatchedPrefKey] || sSPKJustWatchedServerSent || mediaPK.length == 0 ||
        ![feed respondsToSelector:@selector(fetchMoreItems)]) {
        SPKLog(@"JustWatched", @"Tap left to Instagram: setting=%d serverSent=%d",
               [SPKUtils getBoolPref:kSPKJustWatchedPrefKey], sSPKJustWatchedServerSent);
        orig_justWatchedCTATapped(self, _cmd);
        return;
    }
    SPKJustWatchedSeek *seek = [SPKJustWatchedSeek new];
    seek.controller = self;
    seek.feed = feed;
    seek.mediaPK = mediaPK;
    sSPKJustWatchedSeek = seek;
    SPKJustWatchedSetLoading(self, YES);
    SPKJustWatchedStep(seek);
}

// Instagram resets the spinner on every scroll and page.
static void (*orig_setIsLoading)(id, SEL, BOOL);
static void hook_setIsLoading(id self, SEL _cmd, BOOL loading) {
    SPKJustWatchedSeek *seek = sSPKJustWatchedSeek;
    if (seek && [SPKUtils getIvarForObj:seek.controller name:"_justWatchedButton"] == self)
        loading = YES;
    orig_setIsLoading(self, _cmd, loading);
}

// Instagram reports the button being shown, tapped and scrolling through this
// one method. Those events would come from accounts it never gave the button to.
static void (*orig_logButtonAction)(id, SEL, NSInteger, id, id, id, id, id);
static void hook_logButtonAction(id self, SEL _cmd, NSInteger action, id module, id userPK, id logger, id mediaID,
                                 id clickPoint) {
    if (!sSPKJustWatchedServerSent && [SPKUtils getBoolPref:kSPKJustWatchedPrefKey]) {
        SPKLog(@"JustWatched", @"Dropped button event %ld", (long)action);
        return;
    }
    orig_logButtonAction(self, _cmd, action, module, userPK, logger, mediaID, clickPoint);
}

static void (*orig_didReceiveFeedResponse)(id, SEL, id, id, id);
static void hook_didReceiveFeedResponse(id self, SEL _cmd, id source, id response, id config) {
    BOOL filled = SPKJustWatchedFillMediaID(self, response);
    orig_didReceiveFeedResponse(self, _cmd, source, response, config);
    // A reel Instagram accepts but the server left out: the account is not, or no
    // longer, in the rollout.
    if (filled && SPKJustWatchedBoolIvar(self, "_justWatchedIsOnTab"))
        SPKJustWatchedRecordServerAccount(NO);
}

static void SPKJustWatchedInstallHooks(void) {
    Class cls = objc_getClass("IGSundialProfileFeedViewController");
    SEL response = @selector(feedNetworkSource:didReceiveFeedResponse:forRequestConfig:);
    if (class_getInstanceVariable(cls, "_justWatchedCTAEnabled") && class_getInstanceMethod(cls, response))
        MSHookMessageEx(cls, response, (IMP)hook_didReceiveFeedResponse, (IMP *)&orig_didReceiveFeedResponse);

    SEL tapped = NSSelectorFromString(@"_justWatchedCTATapped");
    if (class_getInstanceMethod(cls, tapped)) {
        MSHookMessageEx(cls, tapped, (IMP)hook_justWatchedCTATapped, (IMP *)&orig_justWatchedCTATapped);
        Class button = objc_getClass("_TtC23IGSundialJustWatchedCTA26IGSundialJustWatchedButton");
        if (class_getInstanceMethod(button, @selector(setIsLoading:)))
            MSHookMessageEx(button, @selector(setIsLoading:), (IMP)hook_setIsLoading, (IMP *)&orig_setIsLoading);
    }
    Class logger = objc_getClass("_TtC26IGProfileGridActionsLogger26IGProfileGridActionsLogger");
    SEL log = NSSelectorFromString(
        @"logJustWatchedButtonActionWith:module:profileUserPk:analyticsLogger:sourceMediaId:clickPoint:");
    if (class_getClassMethod(logger, log))
        MSHookMessageEx(object_getClass(logger), log, (IMP)hook_logButtonAction, (IMP *)&orig_logButtonAction);
}

void SPKInstallProfileJustWatchedButtonHooksIfNeeded(void) {
    // Registered regardless of the preference, which the getters re-check on
    // every read, so the toggle applies to the next profile Instagram builds.
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!SPKProfileJustWatchedButtonIsAvailable())
            return;
        SPKMobileConfigOverrideBool(sSPKJustWatchedParam, kSPKJustWatchedPrefKey, YES);
        SPKJustWatchedInstallHooks();
    });
}
