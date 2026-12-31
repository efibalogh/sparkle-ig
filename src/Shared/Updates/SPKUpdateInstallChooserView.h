//  SPKUpdateInstallChooserView.h
//  The update sheet's second page: which app installs the update. One card per signing app that
//  takes a download link, each with that app's icon, most likely first, then Other App, which
//  downloads the update here and offers it through the share sheet. Back returns to the
//  version page and Cancel closes the sheet. The page only reports taps; the sheet does the work.

#import <UIKit/UIKit.h>

@class SPKUpdateSigner;

NS_ASSUME_NONNULL_BEGIN

@interface SPKUpdateInstallChooserView : UIView

- (instancetype)initWithSigners:(NSArray<SPKUpdateSigner *> *)signers
             lastUsedIdentifier:(nullable NSString *)lastUsedIdentifier
                        version:(NSString *)version NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithFrame:(CGRect)frame NS_UNAVAILABLE;
- (instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

@property (nonatomic, copy, nullable) void (^onSelectSigner)(SPKUpdateSigner *signer);
@property (nonatomic, copy, nullable) void (^onSelectOther)(void);
@property (nonatomic, copy, nullable) void (^onBack)(void);
@property (nonatomic, copy, nullable) void (^onCancel)(void);

/// The page title, for VoiceOver focus after the page slides in.
@property (nonatomic, strong, readonly) UIView *headerView;

/// Shows a spinner on `signer`'s card while it is being opened, and holds every other control.
/// nil releases them.
- (void)setBusySigner:(nullable SPKUpdateSigner *)signer;

@end

NS_ASSUME_NONNULL_END
