//  SPKUpdateInstaller.h
//  Hands a release IPA to the app that signs and installs apps on this device.
//
//  iOS has no install API, and re-signing needs the user's certificate, which only their signing
//  app holds. So the update goes to that app in one of two ways:
//
//  - A signing app with an install link (SPKUpdateSigner) gets the release's download URL and
//    fetches, signs and installs the IPA itself. The URL comes from the signed release feed and is
//    https on the release host, but that app does not check the IPA against the feed's hash.
//  - Anything else gets the downloaded, hash-checked file through the share sheet. Signing apps
//    register to open .ipa files, so the sheet lists the ones installed. The share sheet cannot
//    send a file to the app it runs in, so under LiveContainer, LiveContainer itself is not
//    offered; Save to Files and other installers still are.
//
//  Either way the new copy replaces this one only when signed with the same bundle ID and a
//  certificate the device accepts for it.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A signing app that installs an IPA from a download link.
@interface SPKUpdateSigner : NSObject

/// Stable identifier, stored for the last used signer.
@property (nonatomic, copy, readonly) NSString *identifier;
/// The app's name, as the app itself spells it. Not localized.
@property (nonatomic, copy, readonly) NSString *name;
/// The file name, without extension, of its icon in the bundle's Images/UpdateSigners.
@property (nonatomic, copy, readonly) NSString *iconName;
/// YES when the app cannot take the link from here: the link is copied and the app opened, and
/// the user pastes it there.
@property (nonatomic, assign, readonly) BOOL pastesLink;

/// The signers offered for an install of `variant` (SPKUpdateFeed's "standard" or "no-ext"), most
/// likely first. LiveContainer leads when this copy runs inside it. AltStore and SideStore are
/// offered only for the build without extensions, and lead its list after that.
+ (NSArray<SPKUpdateSigner *> *)signersForVariant:(NSString *)variant;

/// The links that hand `buildURL` to this app, in the order to try them. Empty when the URL
/// cannot be expressed for this app.
- (NSArray<NSURL *> *)installURLsForBuildURL:(NSURL *)buildURL;

@end

@interface SPKUpdateInstaller : NSObject

/// Presents the share sheet for `fileURL` over `presenter`, or over the topmost controller.
+ (void)presentInstallForFileURL:(NSURL *)fileURL fromViewController:(nullable UIViewController *)presenter;

/// Opens `signer` with `buildURL`. `opened` is NO when none of its links opened, which means the
/// app is not installed. YES only means an app took the link, not that it installs. Calls back on
/// the main thread.
+ (void)openSigner:(SPKUpdateSigner *)signer buildURL:(NSURL *)buildURL completion:(void (^)(BOOL opened))completion;

/// The identifier of the signer that last opened, or nil.
+ (nullable NSString *)lastUsedSignerIdentifier;

/// The signer that last opened, when `variant` still offers it.
+ (nullable SPKUpdateSigner *)lastUsedSignerForVariant:(NSString *)variant;

@end

NS_ASSUME_NONNULL_END
