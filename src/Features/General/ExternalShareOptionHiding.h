#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// The analytics name Instagram logs for a share sheet destination in the
/// external share row (for example "meta_ai"), lowercased. Stable across
/// languages, so it is the signal to match a destination by, never its label.
/// Nil when the build has no helper for it.
NSString *_Nullable SPKExternalShareOptionLoggingName(NSNumber *option);

/// Hides every button in an `IGExternalShareOptionsView` whose destination
/// matches and flags it `hiddenFromLayout`, so Instagram's own stack layout
/// packs the row without it. Call before the view's layout pass and hand the
/// result to `SPKExternalShareOptionsViewFinishExcluding` after it.
NSArray<UIView *> *_Nullable SPKExternalShareOptionsViewExcludeMatching(UIView *view, BOOL (^matches)(NSString *loggingName));

/// Fallback for a layout pass that still placed an excluded button: hides it
/// and slides the buttons after it left so the row keeps no gap. Returns the
/// number of buttons that needed it.
NSUInteger SPKExternalShareOptionsViewFinishExcluding(NSArray<UIView *> *_Nullable buttons);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
