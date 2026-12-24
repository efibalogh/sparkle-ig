#import "../Gallery/SPKGalleryManager.h"

NS_ASSUME_NONNULL_BEGIN

/// Whether reels scrolling is blocked: the preference is on, or a commitment lock
/// holds it on. Use this instead of reading `reels_disable_scrolling`, which Disable
/// All, a reset or an edited plist can turn off while a lock is active. Cheap enough
/// for hook bodies: the lock state is cached in memory.
FOUNDATION_EXPORT BOOL SPKReelsScrollingDisabled(void);

/// The commitment lock on Disable Scrolling Reels.
///
/// A lock is a set of conditions (time left, permanent, passcode, delayed off) that
/// all have to be met before it can be turned off, so adding one only makes it
/// stricter. The record lives in the keychain and is the only source of truth.
///
/// Time is counted on a clock that runs during sleep and while the app is closed and
/// that the date settings cannot move. It restarts at zero on reboot, so after one
/// only the time since boot is counted: a lock can run long, never short.
///
/// Changes stay undoable until the settings page they were made on is left.
@interface SPKReelsScrollLockManager : SPKGalleryManager

+ (instancetype)sharedManager;

@property (nonatomic, readonly) BOOL isLocked;
@property (nonatomic, readonly) BOOL isPermanent;
@property (nonatomic, readonly) BOOL needsPasscode;
@property (nonatomic, readonly) BOOL delaysTurnOff;
/// Seconds left on the timed condition, 0 when there is none or it has run out.
@property (nonatomic, readonly) NSTimeInterval timeRemaining;
/// There is a timed condition, running or run out.
@property (nonatomic, readonly) BOOL hadTimer;
/// YES while a delayed turn off is counting down.
@property (nonatomic, readonly) BOOL isTurningOff;
/// Seconds until a delayed turn off takes effect, 0 when none is counting down.
@property (nonatomic, readonly) NSTimeInterval turnOffRemaining;
/// How much of the current countdown is left, from 1 to 0.
@property (nonatomic, readonly) CGFloat waitProgress;
@property (nonatomic, readonly) BOOL hasPendingChanges;
/// Locked, and undoing this visit's changes would not remove the lock.
@property (nonatomic, readonly) BOOL isCommitted;
/// Nothing but the passcode or the delay stands in the way.
@property (nonatomic, readonly) BOOL canTurnOff;
/// Short state for a row or footer, nil when unlocked.
@property (nonatomic, readonly, nullable) NSString *statusText;

// Each returns NO, changing nothing, when the keychain refuses the write.
- (BOOL)lockForDuration:(NSTimeInterval)duration;
- (BOOL)lockPermanently;
/// Call after `setPasscode:` succeeded.
- (BOOL)requirePasscode;
- (BOOL)delayTurningOff;

- (BOOL)undoPendingChanges;
/// Ends the lock and switches the setting off, or starts the countdown when the lock
/// delays it. The caller verifies the passcode first when `needsPasscode`.
- (BOOL)turnOff;
- (BOOL)cancelTurnOff;

/// For launches where Sparkle's features are suppressed. Returns NO when the last
/// ones that installed the locked hooks died at startup, so a crashing hook cannot
/// keep Instagram from opening. Skips that launch only; the lock stays.
- (BOOL)beginSuppressedLaunchAttempt;

/// Call before Sparkle closes the app itself, which would otherwise look like a crash
/// to beginSuppressedLaunchAttempt.
- (void)prepareForDeliberateExit;

+ (NSString *)textForInterval:(NSTimeInterval)interval;

#if SPK_DEV
/// Removes the lock in any state, Permanent and unreadable records included. The
/// setting stays on as a normal switch.
- (BOOL)devClearLock;
#endif

@end

NS_ASSUME_NONNULL_END
