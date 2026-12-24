#import <UIKit/UIKit.h>

#import "SPKPlaybackSpeedStore.h"

NS_ASSUME_NONNULL_BEGIN

/// The video a playback panel drives. Surfaces fill in the blocks against their
/// own player objects; every block is re-evaluated on each refresh, so a target
/// that resolves "the current item" lazily follows story/reel changes for free.
@interface SPKPlaybackTarget : NSObject
/// NO once the target no longer shows a video (photo item, cell reused, viewer closed).
@property (nonatomic, copy) BOOL (^isAvailable)(void);
@property (nonatomic, copy) double (^currentTime)(void);
@property (nonatomic, copy) double (^duration)(void);
@property (nonatomic, copy) BOOL (^isPlaying)(void);
/// Performs one precise seek and calls `completion` when the player has landed.
/// The panel never overlaps seeks: a player cancelling its previous seek can
/// stay stuck buffering, so requests made meanwhile are coalesced.
@property (nonatomic, copy) void (^seek)(double time, void (^completion)(void));
@property (nonatomic, copy) void (^togglePlayback)(void);
/// Restarts a video that was playing before a seek but stalled after it. Optional.
@property (nonatomic, copy, nullable) void (^resumeAfterSeek)(void);
/// The model object speeds are keyed by for the "This Video" scope.
@property (nonatomic, copy) id _Nullable (^speedItem)(void);
@property (nonatomic, copy) void (^applySpeed)(double speed);
/// Where the panel collapses when the view it grew out of has gone. Defaults to the anchor.
@property (nonatomic, copy, nullable) UIView *_Nullable (^fallbackSource)(void);
@end

#ifdef __cplusplus
extern "C" {
#endif

/// Shows the floating playback panel next to `anchor`, replacing any panel already on screen.
void SPKPlaybackPanelPresent(UIView *anchor, SPKPlaybackSurface surface, SPKPlaybackTarget *target);
/// Like SPKPlaybackPanelPresent, but grows out of and covers `source`, while the
/// panel's lifetime still follows `anchor` (it closes when the anchor goes away).
void SPKPlaybackPanelPresentFromSource(UIView *anchor, UIView *_Nullable source, SPKPlaybackSurface surface, SPKPlaybackTarget *target);
/// Hands an open panel a replacement for a source view that went away (for
/// example a speed label rebuilt after the speed passed through 1x), so the new
/// view is covered too and the panel collapses into it.
void SPKPlaybackPanelAdoptSource(UIView *anchor, UIView *source);
void SPKPlaybackPanelDismiss(BOOL animated);
BOOL SPKPlaybackPanelIsPresentedForAnchor(UIView *_Nullable anchor);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
