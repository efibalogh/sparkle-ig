#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../../App/SPKPerfMeter.h"
#import "../../Shared/Settings/SPKReelsScrollLockManager.h"

// Instagram's reels-style home feed scrolls in a subclass of the reels viewer's
// collection view. Blocking it would freeze Home rather than the reels viewer.
static BOOL SPKIsHomeFeedCollectionView(UIView *view) {
    Class homeClass = SPKCachedClass("_TtC41IGHomeSundialFeedCollectionViewComponents31IGHomeSundialFeedCollectionView");
    return homeClass && [view isKindOfClass:homeClass];
}

FOUNDATION_EXPORT void SPKInstallReelsAutoScrollDefaultHooksIfEnabled(void);

%group SPKDisableScrollingReelsHooks

%hook IGUnifiedVideoCollectionView
- (void)didMoveToWindow {
    %orig;
    SPK_PERF_SCOPE(@"DisableScrollingReels.didMoveToWindow");

    if (SPKReelsScrollingDisabled() && !SPKIsHomeFeedCollectionView(self)) {
        SPKLog(@"General", @"[Sparkle] Disabling scrolling reels");

        self.scrollEnabled = false;
    }
}

- (void)setScrollEnabled:(BOOL)arg1 {
    if (SPKReelsScrollingDisabled() && !SPKIsHomeFeedCollectionView(self)) {
        SPKLog(@"General", @"[Sparkle] Disabling scrolling reels");

        return %orig(NO);
    }

    return %orig;
}
%end

// Disable auto-scrolling reels
%hook _TtC19IGSundialAutoScroll19IGSundialAutoScroll
- (void)setIsEnabled:(BOOL)enabled {
    if (SPKReelsScrollingDisabled()) {
        %orig(NO);
    } else {
        %orig(enabled);
    }
}

// 448+ made isEnabled computed; the user's choice goes through this setter.
- (void)setUserEnabled:(BOOL)enabled {
    %orig(SPKReelsScrollingDisabled() ? NO : enabled);
}
%end

%end

void SPKInstallDisableScrollingReelsHooksIfEnabled(void) {
    if (!SPKReelsScrollingDisabled())
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKDisableScrollingReelsHooks);
    });
}

// Disable All and safe mode skip every feature, which would otherwise undo a lock.
// Installs only while one is active, so a hook that crashes can still be bypassed
// that way once the lock has ended.
void SPKInstallReelsScrollLockHooksIfLocked(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKReelsScrollLockManager *lock = [SPKReelsScrollLockManager sharedManager];
        if (!lock.isLocked || ![lock beginSuppressedLaunchAttempt])
            return;
        SPKInstallDisableScrollingReelsHooksIfEnabled();
        // Turns off an auto scroll that was already on before the lock.
        SPKInstallReelsAutoScrollDefaultHooksIfEnabled();
    });
}
