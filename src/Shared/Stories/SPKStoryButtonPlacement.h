#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

CGRect SPKStoryFloatingButtonFrame(UIView *overlayView, CGFloat size);

/// Keeps a Sparkle story button above Instagram's overlay content (IG re-adds its
/// bottom gradient when it rebuilds the footer) without fighting the other Sparkle
/// buttons for the very top. Reordering subviews invalidates the overlay's layout,
/// so several buttons each bringing themselves to the front on every pass keep the
/// overlay laying out at display rate. The button is only moved when a view that
/// is not a Sparkle story button sits above it.
void SPKStoryKeepButtonAboveInstagramViews(UIView *overlayView, UIView *button);

#ifdef __cplusplus
}
#endif
