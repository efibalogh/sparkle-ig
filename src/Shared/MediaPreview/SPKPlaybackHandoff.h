#import "SPKMediaItem.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Whether an expanded video continues from where the source video was playing.
FOUNDATION_EXPORT BOOL SPKExpandedVideoResumeEnabled(void);

/// Current position, in seconds, of an Instagram player object (a reels cell, a
/// feed video view through its playback controller, a feed clip cell). Returns -1
/// when the object exposes no playback clock. Calls only clock getters, so it is
/// safe on arbitrary views.
FOUNDATION_EXPORT NSTimeInterval SPKPlaybackTimeFromObject(id _Nullable object);

/// Position of an IGSundialViewerVideoCell, including 410, where the clock lives
/// on the cell's video view. Returns -1 when unknown.
FOUNDATION_EXPORT NSTimeInterval SPKPlaybackTimeFromReelsVideoCell(id _Nullable cell);

/// Position of the video playing inside `root`, searched breadth-first. When the
/// tree holds several players (carousel pages), the one with the largest on-screen
/// area wins; `outVisibleArea` receives that area. Off-screen players are ignored.
/// Returns -1 when none is found.
FOUNDATION_EXPORT NSTimeInterval SPKPlaybackTimeInViewTree(UIView *_Nullable root, CGFloat *_Nullable outVisibleArea, UIView *_Nullable *_Nullable outPlayerView);

/// Current position of the Swift IGVideoView's playback, or -1.
FOUNDATION_EXPORT NSTimeInterval SPKPlaybackStatusTime(UIView *_Nullable playerView);

/// Seeks an Instagram player view found by the tree search. Only the Swift
/// IGVideoView (feed and profile posts) is supported. Returns NO when unsupported.
FOUNDATION_EXPORT BOOL SPKPlaybackSeekPlayerView(UIView *_Nullable playerView, NSTimeInterval time);

/// Moves a player view (as SPKPlaybackSeekPlayerView) to where the expanded viewer
/// stopped. Instagram restarts these videos after a full-screen presentation over
/// them. nil without a player view.
FOUNDATION_EXPORT SPKPlaybackReturnHandler _Nullable SPKPlaybackReturnHandlerForPlayerView(UIView *_Nullable playerView);

/// Length of an IGSundialViewerVideoCell's video, from its video view, or -1.
FOUNDATION_EXPORT NSTimeInterval SPKPlaybackDurationFromReelsVideoCell(id _Nullable cell);

/// Seeks an IGSundialViewerVideoCell through the cell's own seek, or on 410 through
/// its video view's. `precise` NO lands on the keyframe at or before `time`. Returns
/// NO when neither has the expected signature.
FOUNDATION_EXPORT BOOL SPKPlaybackSeekReelsVideoCell(id _Nullable cell, NSTimeInterval time, BOOL precise);

NS_ASSUME_NONNULL_END
