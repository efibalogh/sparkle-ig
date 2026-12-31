#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Sheet for choosing, tightening, undoing and ending the commitment lock on
/// Disable Scrolling Reels.
@interface SPKReelsScrollLockViewController : UIViewController

/// `onClose` runs once the sheet is gone. `turnedOff` is YES when the setting itself
/// was switched off from the sheet, which needs a restart.
+ (void)presentFromViewController:(UIViewController *)presenter
                          onClose:(void (^_Nullable)(BOOL turnedOff))onClose;

@end

NS_ASSUME_NONNULL_END
