#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The "new version available" sheet: the latest version against the installed one, a link to the
/// full changelog, and a button that hands off to this install's update channel. On a sideloaded
/// install with a signed release, Update slides the sheet over to a second page that asks which
/// app installs the update (SPKUpdateInstallChooserView), or goes straight to the one used last.
/// Not Now (or a swipe down from the compact height) closes it until the next launch; Skip
/// silences that version for good. The sheet is only as tall as its content.
@interface SPKUpdateSheetViewController : UIViewController

/// Presents the sheet from `presenter`, or the top controller when nil. Does nothing while that
/// controller is already presenting something.
+ (void)presentFromViewController:(nullable UIViewController *)presenter;

/// Same, and with `announce` the sheet lands with a haptic: for the launch prompt, which arrives
/// unasked, rather than a tap on the version row.
+ (void)presentFromViewController:(nullable UIViewController *)presenter announce:(BOOL)announce;

#if SPK_DEV
/// Opens the sheet on its install page, listing the apps for `variant` ("standard" or "no-ext")
/// rather than this install's. The download link still comes from this install's build.
+ (void)presentInstallPageFromViewController:(nullable UIViewController *)presenter variant:(nullable NSString *)variant;
#endif

@end

NS_ASSUME_NONNULL_END
