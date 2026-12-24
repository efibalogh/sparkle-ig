#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// A button showing the current speed as plain text over the video. The caller sizes
/// it, tags it and adds the tap action.
UIButton *SPKPlaybackSpeedIndicatorCreate(void);

/// The visible text of an indicator. It lives in an SPKChromeCanvas rather than being
/// the button's own title, so "Hide UI on Capture" redacts it.
UILabel *_Nullable SPKPlaybackSpeedIndicatorLabel(UIButton *_Nullable indicator);

/// Shows a speed without animating the text change.
void SPKPlaybackSpeedIndicatorSetSpeed(UIButton *indicator, double speed);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
