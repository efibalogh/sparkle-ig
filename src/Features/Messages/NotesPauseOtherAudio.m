#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "../../InstagramHeaders.h"
#import "../../Utils.h"

// * Pause other audio while viewing music notes
// Instagram keeps its audio session mixable while browsing, so opening a note
// that carries a song plays the preview on top of whatever another app is
// playing. Note playback reports its state through IGAudioPlayerListener
// callbacks on the note's audio owner.
//
// The claim is an exclusive client registered with Instagram's own audio session
// manager: the manager drops the mix-with-others option and iOS pauses the other
// app. Going through the manager keeps Instagram's bookkeeping consistent; it
// re-merges client options on its own transitions and would revert a category
// change made behind its back.
//
// Timing is what makes this feel right:
//   * Claim when the note starts preparing its audio, not when it starts
//     playing. Instagram activates the session on a background queue and iOS
//     fades the other app out, so a claim at first play leaves the note silent
//     until the fade ends. Claiming at prepare hides both behind the download.
//   * Hold a note player's start until the other app is quiet (see Start gate),
//     so the song begins into silence instead of over the other app's fade.
//   * Hold the claim for the whole viewing session. Releasing lets the other
//     app resume, so releasing per note makes it start and stop on every swipe.
//     The claim stays while the screen that showed the note is on screen (also
//     through paused or silent notes) and is released once it is gone.
//     A screen that has been deallocated counts as gone. On 410.1.0 the notes
//     manager has no view, so the presented note sheet stands in for it.
//   * When no screen can be found, release after a short grace period with no
//     note playing, long enough to cover the gap between two notes on a swipe.
//
// Builds without the client API fall back to a direct category switch that is
// restored on release.
//
// Audio owners:
//   latest: IGNotesConsumptionCard.IGNotesConsumptionAudioPlayingManager
//   410.1.0: the same manager, plus the note details screen and the music
//            consumption content controller, which listen to the player directly.

static NSString *const kSPKNotesPauseOtherAudioPrefKey = @"msgs_notes_pause_other_audio";

static NSTimeInterval const kSPKNotesAudioWatchInterval = 0.25;
static NSTimeInterval const kSPKNotesAudioReleaseGrace = 1.5;

typedef NS_ENUM(NSInteger, SPKNotesAudioEvent) {
    SPKNotesAudioEventPrepare,
    SPKNotesAudioEventPlay,
    SPKNotesAudioEventEnd,
};

static id sSPKNotesAudioClient;
static BOOL sSPKNotesAudioClaimed;
static BOOL sSPKNotesAudioPlaying;
static CFAbsoluteTime sSPKNotesAudioLastActivity;
static __weak UIViewController *sSPKNotesAudioScreen;
// Set once a screen was found; a nil weak reference then means it was closed.
static BOOL sSPKNotesAudioHadScreen;
static dispatch_source_t sSPKNotesAudioWatchdog;

static BOOL sSPKNotesAudioUsedFallback;
static AVAudioSessionCategory sSPKNotesAudioRestoreCategory;
static AVAudioSessionMode sSPKNotesAudioRestoreMode;
static AVAudioSessionCategoryOptions sSPKNotesAudioRestoreOptions;

#pragma mark - Owner inspection

static Class SPKNotesAudioResolveClass(NSString *dotted, NSString *mangled) {
    Class cls = objc_getClass(dotted.UTF8String);
    if (!cls && mangled)
        cls = objc_getClass(mangled.UTF8String);
    if (!cls)
        cls = NSClassFromString(dotted);
    return cls;
}

static Ivar SPKNotesAudioFindIvar(id object, const char *name) {
    for (Class cls = object_getClass(object); cls && cls != NSObject.class; cls = class_getSuperclass(cls)) {
        Ivar ivar = class_getInstanceVariable(cls, name);
        if (ivar)
            return ivar;
    }
    return NULL;
}

// The view the note card is drawn in. The manager keeps it in a Swift field;
// the 410 listeners are view controllers themselves.
static UIView *SPKNotesAudioAnchorView(id owner) {
    if ([owner isKindOfClass:UIViewController.class])
        return [(UIViewController *)owner viewIfLoaded];
    Ivar ivar = SPKNotesAudioFindIvar(owner, "onscreenView");
    if (!ivar)
        return nil;
    @try {
        id view = object_getIvar(owner, ivar);
        return [view isKindOfClass:UIView.class] ? view : nil;
    } @catch (__unused NSException *exception) {
        return nil;
    }
}

// Swift Bool field; reads as one byte. Missing or unreadable means enabled.
static BOOL SPKNotesAudioOwnerHasAudioEnabled(id owner) {
    Ivar ivar = SPKNotesAudioFindIvar(owner, "isAudioEnabled");
    if (!ivar)
        return YES;
    const char *type = ivar_getTypeEncoding(ivar);
    if (type && type[0] != '\0' && strcmp(type, "B") != 0 && strcmp(type, "c") != 0)
        return YES;
    uint8_t value = *((uint8_t *)(__bridge void *)owner + ivar_getOffset(ivar));
    return value != 0;
}

// A prepare for a card that is not on screen is a prefetch, not a viewed note.
static BOOL SPKNotesAudioViewIsOnScreen(UIView *view) {
    UIWindow *window = view.window;
    if (!window || window.hidden)
        return NO;
    for (UIView *v = view; v; v = v.superview) {
        if (v.hidden || v.alpha < 0.01)
            return NO;
    }
    CGRect frame = [view convertRect:view.bounds toView:window];
    CGRect visible = CGRectIntersection(frame, window.bounds);
    if (CGRectIsNull(visible))
        return NO;
    return visible.size.width * visible.size.height >= 0.5 * frame.size.width * frame.size.height;
}

// The screen hosting the note: the outermost content controller below any
// navigation or tab container.
static UIViewController *SPKNotesAudioScreenForView(UIView *view) {
    UIViewController *vc = nil;
    for (UIResponder *r = view; r; r = r.nextResponder) {
        if ([r isKindOfClass:UIViewController.class]) {
            vc = (UIViewController *)r;
            break;
        }
    }
    while (vc.parentViewController &&
           ![vc.parentViewController isKindOfClass:UINavigationController.class] &&
           ![vc.parentViewController isKindOfClass:UITabBarController.class]) {
        vc = vc.parentViewController;
    }
    return vc;
}

// 410.1.0's notes manager has no view, so a claim made from its player cannot
// find the screen through the card. The note sheet is presented over the inbox,
// so the topmost presented controller at claim time is the note screen. Only a
// presented controller counts; the root would never go away while browsing.
static UIViewController *SPKNotesAudioPresentedTopScreen(void) {
    UIWindow *keyWindow = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive)
            continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) {
                keyWindow = window;
                break;
            }
        }
    }
    UIViewController *vc = keyWindow.rootViewController;
    UIViewController *top = nil;
    while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
        vc = vc.presentedViewController;
        top = vc;
    }
    return top;
}

static BOOL SPKNotesAudioScreenIsShowing(UIViewController *screen) {
    UIView *view = screen.viewIfLoaded;
    if (!view.window || view.window.hidden)
        return NO;
    // Pushed over, or covered by something presented full screen.
    UINavigationController *nav = screen.navigationController;
    if (nav && nav.topViewController != screen && ![nav.topViewController isKindOfClass:screen.class])
        return NO;
    UIViewController *presented = screen.presentedViewController;
    if (presented && !presented.isBeingDismissed &&
        (presented.modalPresentationStyle == UIModalPresentationFullScreen ||
         presented.modalPresentationStyle == UIModalPresentationOverFullScreen))
        return NO;
    return YES;
}

#pragma mark - Claim and release

static BOOL SPKNotesAudioClaimWithSessionManager(void) {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    sSPKNotesAudioRestoreCategory = session.category;
    sSPKNotesAudioRestoreMode = session.mode;
    sSPKNotesAudioRestoreOptions = session.categoryOptions;
    Class clientClass = NSClassFromString(@"IGAudioSessionClient");
    if (![clientClass respondsToSelector:@selector(newExclusiveClient)])
        return NO;
    id client = nil;
    @try {
        client = [clientClass newExclusiveClient];
    } @catch (__unused NSException *exception) {
        client = nil;
    }
    if (!client)
        return NO;

    // Instagram's completion blocks take arguments we do not need; a block with
    // no parameters is safe to call with any.
    void (^completion)(void) = ^{
    };
    @try {
        if ([client respondsToSelector:@selector(activateClientWithCompletion:)]) {
            [client activateClientWithCompletion:completion];
        } else {
            Class managerClass = NSClassFromString(@"IGAudioSessionManager");
            id manager = [managerClass respondsToSelector:@selector(sharedInstance)] ? [managerClass sharedInstance] : nil;
            if (![manager respondsToSelector:@selector(_registerAndActivateAudioClient:completion:)])
                return NO;
            [manager _registerAndActivateAudioClient:client completion:completion];
        }
    } @catch (NSException *exception) {
        SPKLog(@"NotesAudio", @"Exclusive client activation threw: %@", exception);
        return NO;
    }
    sSPKNotesAudioClient = client;
    return YES;
}

static BOOL SPKNotesAudioClaimWithAVAudioSession(void) {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    sSPKNotesAudioRestoreCategory = session.category;
    sSPKNotesAudioRestoreMode = session.mode;
    sSPKNotesAudioRestoreOptions = session.categoryOptions;
    NSError *error = nil;
    if (![session setCategory:AVAudioSessionCategoryPlayback mode:session.mode options:0 error:&error] ||
        ![session setActive:YES error:&error]) {
        SPKLog(@"NotesAudio", @"Fallback session claim failed: %@", error);
        return NO;
    }
    sSPKNotesAudioUsedFallback = YES;
    return YES;
}

static void SPKNotesAudioStopWatchdog(void) {
    if (sSPKNotesAudioWatchdog) {
        dispatch_source_cancel(sSPKNotesAudioWatchdog);
        sSPKNotesAudioWatchdog = nil;
    }
}

// 410.1.0's manager has no client deactivation: unregistering only drops the
// client from its table and leaves the session exclusive, so the other app is
// never told it may resume. Put the pre-claim options back, then bounce the
// session with notify-others so iOS sends the other app its resume. The bounce
// is skipped while another Instagram client still holds audio, and the session
// is reactivated straight away so the manager's own activated state stays true.
static void SPKNotesAudioHandBackWithoutManager(void) {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    NSError *error = nil;
    if (sSPKNotesAudioRestoreCategory && session.categoryOptions != sSPKNotesAudioRestoreOptions) {
        if (![session setCategory:sSPKNotesAudioRestoreCategory
                             mode:sSPKNotesAudioRestoreMode ?: AVAudioSessionModeDefault
                          options:sSPKNotesAudioRestoreOptions
                            error:&error])
            SPKLog(@"NotesAudio", @"Restoring session options failed: %@", error);
    }

    id manager = [NSClassFromString(@"IGAudioSessionManager") sharedInstance];
    NSUInteger otherClients = 0;
    Ivar clientsIvar = manager ? class_getInstanceVariable(object_getClass(manager), "_activeAudioClients") : NULL;
    if (clientsIvar) {
        id clients = object_getIvar(manager, clientsIvar);
        if ([clients respondsToSelector:@selector(count)])
            otherClients = [clients count];
    }
    if (otherClients > 0) {
        SPKLog(@"NotesAudio", @"Skipping resume bounce; %lu Instagram audio clients still active",
               (unsigned long)otherClients);
        return;
    }

    error = nil;
    if (![session setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:&error])
        SPKLog(@"NotesAudio", @"Resume bounce deactivate failed: %@", error);
    error = nil;
    if (![session setActive:YES error:&error])
        SPKLog(@"NotesAudio", @"Resume bounce reactivate failed: %@", error);
}

static void SPKNotesAudioRelease(NSString *reason) {
    SPKNotesAudioStopWatchdog();
    sSPKNotesAudioScreen = nil;
    sSPKNotesAudioHadScreen = NO;
    sSPKNotesAudioPlaying = NO;
    if (!sSPKNotesAudioClaimed)
        return;
    sSPKNotesAudioClaimed = NO;

    id client = sSPKNotesAudioClient;
    sSPKNotesAudioClient = nil;
    if (client) {
        @try {
            if ([client respondsToSelector:@selector(deactivateClientWithCompletion:)]) {
                [client deactivateClientWithCompletion:^{
                }];
            } else {
                id manager = [NSClassFromString(@"IGAudioSessionManager") sharedInstance];
                if ([manager respondsToSelector:@selector(unregisterClient:)])
                    [manager unregisterClient:client];
                SPKNotesAudioHandBackWithoutManager();
            }
        } @catch (NSException *exception) {
            SPKLog(@"NotesAudio", @"Exclusive client release threw: %@", exception);
        }
    }

    if (sSPKNotesAudioUsedFallback) {
        sSPKNotesAudioUsedFallback = NO;
        if (sSPKNotesAudioRestoreCategory) {
            [AVAudioSession.sharedInstance setCategory:sSPKNotesAudioRestoreCategory
                                                  mode:sSPKNotesAudioRestoreMode ?: AVAudioSessionModeDefault
                                               options:sSPKNotesAudioRestoreOptions
                                                 error:nil];
        }
    }
    SPKLog(@"NotesAudio", @"Released exclusive audio (%@)", reason);
}

static void SPKNotesAudioWatchdogTick(void) {
    if (!sSPKNotesAudioClaimed) {
        SPKNotesAudioStopWatchdog();
        return;
    }
    if (![SPKUtils getBoolPref:kSPKNotesPauseOtherAudioPrefKey]) {
        SPKNotesAudioRelease(@"preference off");
        return;
    }
    UIViewController *screen = sSPKNotesAudioScreen;
    // The screen is often deallocated by the time the dismissal finishes; that
    // is the user leaving, not a reason to wait out the grace period.
    if (!screen && sSPKNotesAudioHadScreen) {
        SPKNotesAudioRelease(@"screen closed");
        return;
    }
    if (screen) {
        if (!SPKNotesAudioScreenIsShowing(screen))
            SPKNotesAudioRelease([NSString stringWithFormat:@"left %@", NSStringFromClass(screen.class)]);
        return;
    }
    // No screen to follow: release once nothing has played for the grace period.
    if (!sSPKNotesAudioPlaying && CFAbsoluteTimeGetCurrent() - sSPKNotesAudioLastActivity >= kSPKNotesAudioReleaseGrace)
        SPKNotesAudioRelease(@"idle");
}

static void SPKNotesAudioStartWatchdog(void) {
    if (sSPKNotesAudioWatchdog)
        return;
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    uint64_t interval = (uint64_t)(kSPKNotesAudioWatchInterval * NSEC_PER_SEC);
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)interval), interval, interval / 4);
    dispatch_source_set_event_handler(timer, ^{
        SPKNotesAudioWatchdogTick();
    });
    sSPKNotesAudioWatchdog = timer;
    dispatch_resume(timer);
}

static void SPKNotesAudioHandleActivity(id owner, SPKNotesAudioEvent event) {
    if (![SPKUtils getBoolPref:kSPKNotesPauseOtherAudioPrefKey])
        return;
    UIView *anchor = SPKNotesAudioAnchorView(owner);
    if (event == SPKNotesAudioEventPrepare) {
        // Prepare is only trusted for a card the user is looking at; without a
        // view to check, wait for actual playback.
        if (!anchor || !SPKNotesAudioViewIsOnScreen(anchor))
            return;
    }
    if (!SPKNotesAudioOwnerHasAudioEnabled(owner))
        return;

    sSPKNotesAudioLastActivity = CFAbsoluteTimeGetCurrent();
    if (event == SPKNotesAudioEventPlay)
        sSPKNotesAudioPlaying = YES;
    UIViewController *screen = anchor ? SPKNotesAudioScreenForView(anchor) : nil;
    if (!screen && !sSPKNotesAudioHadScreen && event == SPKNotesAudioEventPlay)
        screen = SPKNotesAudioPresentedTopScreen();
    if (screen) {
        sSPKNotesAudioScreen = screen;
        sSPKNotesAudioHadScreen = YES;
    }

    if (!sSPKNotesAudioClaimed) {
        // Nothing to pause; leave Instagram's session alone.
        if (!AVAudioSession.sharedInstance.isOtherAudioPlaying)
            return;
        if (!SPKNotesAudioClaimWithSessionManager() && !SPKNotesAudioClaimWithAVAudioSession())
            return;
        sSPKNotesAudioClaimed = YES;
        SPKLog(@"NotesAudio", @"Claimed exclusive audio on %@ (screen=%@ fallback=%d)",
               event == SPKNotesAudioEventPrepare ? @"prepare" : @"play",
               screen ? NSStringFromClass(screen.class) : @"none", sSPKNotesAudioUsedFallback);
    }
    SPKNotesAudioStartWatchdog();
}

static void SPKNotesAudioHandle(id owner, SPKNotesAudioEvent event) {
    dispatch_block_t work = ^{
        if (event == SPKNotesAudioEventEnd) {
            // Keep the claim; the watchdog decides when the viewing session is over.
            sSPKNotesAudioPlaying = NO;
            sSPKNotesAudioLastActivity = CFAbsoluteTimeGetCurrent();
            return;
        }
        SPKNotesAudioHandleActivity(owner, event);
    };
    if (NSThread.isMainThread)
        work();
    else
        dispatch_async(dispatch_get_main_queue(), work);
}

#pragma mark - Start gate

// Claiming only tells iOS to interrupt the other app; the other app then fades
// out on its own schedule. Started straight away, the note plays over that fade.
// So a note player's start is held until the other app has gone quiet (or a
// short cap passes), which makes the song begin into silence. Instagram's audio
// players keep their listeners in a hash table; a player is a note player when
// one of the note audio owners is listening to it.

static NSTimeInterval const kSPKNotesAudioStartPollInterval = 0.05;
static NSTimeInterval const kSPKNotesAudioStartMaxWait = 1.5;
static char kSPKNotesAudioPendingStartKey;

static NSArray<Class> *sSPKNotesAudioListenerClasses;

static id SPKNotesAudioListenerForPlayer(id player) {
    Ivar ivar = SPKNotesAudioFindIvar(player, "listeners");
    if (!ivar)
        return nil;
    id table = nil;
    @try {
        table = object_getIvar(player, ivar);
    } @catch (__unused NSException *exception) {
        return nil;
    }
    if (![table respondsToSelector:@selector(allObjects)])
        return nil;
    // Prefer a listener that is a view controller: it leads to the note screen.
    id match = nil;
    for (id listener in [table allObjects]) {
        for (Class cls in sSPKNotesAudioListenerClasses) {
            if (![listener isKindOfClass:cls])
                continue;
            if ([listener isKindOfClass:UIViewController.class])
                return listener;
            match = match ?: listener;
        }
    }
    return match;
}

static void SPKNotesAudioCancelPendingStart(id player) {
    objc_setAssociatedObject(player, &kSPKNotesAudioPendingStartKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void SPKNotesAudioWaitThenStart(id player, NSObject *token, CFAbsoluteTime began, void (^start)(void)) {
    if (objc_getAssociatedObject(player, &kSPKNotesAudioPendingStartKey) != token)
        return; // Paused, stopped or restarted while waiting.
    NSTimeInterval waited = CFAbsoluteTimeGetCurrent() - began;
    if (AVAudioSession.sharedInstance.isOtherAudioPlaying && waited < kSPKNotesAudioStartMaxWait) {
        __weak id weakPlayer = player;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kSPKNotesAudioStartPollInterval * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
                           id strongPlayer = weakPlayer;
                           if (strongPlayer)
                               SPKNotesAudioWaitThenStart(strongPlayer, token, began, start);
                       });
        return;
    }
    SPKNotesAudioCancelPendingStart(player);
    start();
}

static void SPKNotesAudioHookPlayer(Class cls) {
    if (!cls)
        return;
    SEL startSel = NSSelectorFromString(@"startPlaybackWith:");
    if (class_getInstanceMethod(cls, startSel)) {
        IMP *original = (IMP *)calloc(1, sizeof(IMP));
        IMP replacement = imp_implementationWithBlock(^(id self, long long reason) {
            void (^start)(void) = ^{
                if (*original)
                    ((void (*)(id, SEL, long long))*original)(self, startSel, reason);
            };
            if (!NSThread.isMainThread || ![SPKUtils getBoolPref:kSPKNotesPauseOtherAudioPrefKey] ||
                !AVAudioSession.sharedInstance.isOtherAudioPlaying) {
                start();
                return;
            }
            id listener = SPKNotesAudioListenerForPlayer(self);
            if (!listener) {
                start();
                return;
            }
            SPKNotesAudioHandleActivity(listener, SPKNotesAudioEventPlay);
            if (!sSPKNotesAudioClaimed) {
                start();
                return;
            }
            NSObject *token = [NSObject new];
            objc_setAssociatedObject(self, &kSPKNotesAudioPendingStartKey, token, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            SPKNotesAudioWaitThenStart(self, token, CFAbsoluteTimeGetCurrent(), start);
        });
        MSHookMessageEx(cls, startSel, replacement, original);
    }

    for (NSString *name in @[ @"pausePlaybackWith:", @"stopPlaybackWith:" ]) {
        SEL sel = NSSelectorFromString(name);
        if (!class_getInstanceMethod(cls, sel))
            continue;
        IMP *original = (IMP *)calloc(1, sizeof(IMP));
        IMP replacement = imp_implementationWithBlock(^(id self, long long reason) {
            SPKNotesAudioCancelPendingStart(self);
            if (*original)
                ((void (*)(id, SEL, long long))*original)(self, sel, reason);
        });
        MSHookMessageEx(cls, sel, replacement, original);
    }
}

#pragma mark - Listener hooks

static void SPKNotesAudioHookSingleArg(Class cls, SEL selector, SPKNotesAudioEvent event) {
    if (!cls || !class_getInstanceMethod(cls, selector))
        return;
    IMP *original = (IMP *)calloc(1, sizeof(IMP));
    IMP replacement = imp_implementationWithBlock(^(id self, id arg) {
        // Claim before Instagram starts the player so the session is exclusive
        // by the time the first buffer plays.
        if (event != SPKNotesAudioEventEnd)
            SPKNotesAudioHandle(self, event);
        if (*original)
            ((void (*)(id, SEL, id))*original)(self, selector, arg);
        if (event == SPKNotesAudioEventEnd)
            SPKNotesAudioHandle(self, event);
    });
    MSHookMessageEx(cls, selector, replacement, original);
}

static void SPKNotesAudioHookFailure(Class cls) {
    SEL selector = @selector(audioPlayer:didFailWithError:);
    if (!cls || !class_getInstanceMethod(cls, selector))
        return;
    IMP *original = (IMP *)calloc(1, sizeof(IMP));
    IMP replacement = imp_implementationWithBlock(^(id self, id player, id error) {
        if (*original)
            ((void (*)(id, SEL, id, id))*original)(self, selector, player, error);
        SPKNotesAudioHandle(self, SPKNotesAudioEventEnd);
    });
    MSHookMessageEx(cls, selector, replacement, original);
}

static void SPKNotesAudioHookListener(Class cls) {
    if (!cls)
        return;
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerWillPrepareAudio:), SPKNotesAudioEventPrepare);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidPrepareAudio:), SPKNotesAudioEventPrepare);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidLoadAudio:), SPKNotesAudioEventPrepare);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidInitialPlay:), SPKNotesAudioEventPlay);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidUnpause:), SPKNotesAudioEventPlay);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidPause:), SPKNotesAudioEventEnd);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidStop:), SPKNotesAudioEventEnd);
    SPKNotesAudioHookSingleArg(cls, @selector(audioPlayerDidPlayToEnd:), SPKNotesAudioEventEnd);
    SPKNotesAudioHookFailure(cls);
}

// Installed unconditionally; the preference is re-checked on every event, so the
// toggle applies without a restart.
void SPKInstallNotesPauseOtherAudioHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class manager = SPKNotesAudioResolveClass(@"IGNotesConsumptionCard.IGNotesConsumptionAudioPlayingManager",
                                                  @"_TtC22IGNotesConsumptionCard37IGNotesConsumptionAudioPlayingManager");
        // 410.1.0 listeners. The details screen is a Swift class on newer builds
        // and no longer listens to the player there.
        Class details = NSClassFromString(@"IGDirectNoteDetailsViewController");
        Class musicContent = SPKNotesAudioResolveClass(@"IGNotesConsumptionUI.IGNotesConsumptionMusicContentViewController",
                                                       @"_TtC20IGNotesConsumptionUI44IGNotesConsumptionMusicContentViewController");
        SPKNotesAudioHookListener(manager);
        SPKNotesAudioHookListener(details);
        SPKNotesAudioHookListener(musicContent);

        NSMutableArray<Class> *listenerClasses = [NSMutableArray array];
        if (manager)
            [listenerClasses addObject:manager];
        if (details)
            [listenerClasses addObject:details];
        if (musicContent)
            [listenerClasses addObject:musicContent];
        sSPKNotesAudioListenerClasses = listenerClasses.copy;
        SPKNotesAudioHookPlayer(SPKNotesAudioResolveClass(@"IGAudioPlayer.IGAudioPlayer", @"_TtC13IGAudioPlayer13IGAudioPlayer"));
        SPKNotesAudioHookPlayer(SPKNotesAudioResolveClass(@"IGAudioPlayer.IGStatelessAudioPlayer",
                                                          @"_TtC13IGAudioPlayer22IGStatelessAudioPlayer"));
        SPKLog(@"NotesAudio", @"Hooked note audio listeners manager=%d details=%d musicContent=%d",
               manager != nil, details != nil, musicContent != nil);
    });
}
