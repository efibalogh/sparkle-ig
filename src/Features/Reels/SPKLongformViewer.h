#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// Whether this Instagram build has the long-form video viewer (455 and later).
BOOL SPKLongformViewerIsAvailable(void);

Class _Nullable SPKLongformSurfaceClass(void);
Class _Nullable SPKLongformFooterClass(void);
Class _Nullable SPKLongformNavBarClass(void);
Class _Nullable SPKLongformNavBarGroupClass(void);

/// The long-form viewer a view belongs to, or nil when the view is used elsewhere
/// or is not in a hierarchy yet.
UIViewController *_Nullable SPKLongformViewerForView(UIView *_Nullable view);

/// The IGMedia a long-form viewer is showing.
id _Nullable SPKLongformMediaForViewer(UIViewController *_Nullable viewer);

/// A Swift Bool ivar, which is stored as one byte that object readers cannot return.
BOOL SPKLongformBoolIvar(id _Nullable object, const char *name);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
