//  SPKUpdateInstaller.h
//  Hands a release IPA to the app that signs and installs apps on this device.
//
//  iOS has no install API, and re-signing needs the user's certificate, which only their signing
//  app holds. So the downloaded, hash-checked file goes to that app through the share sheet:
//  signing apps register to open .ipa files, so the sheet lists the ones installed. The share
//  sheet cannot send a file to the app it runs in, so under LiveContainer, LiveContainer itself is
//  not offered; Save to Files and other installers still are.
//
//  The new copy replaces this one only when signed with the same bundle ID and a certificate the
//  device accepts for it.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SPKUpdateInstaller : NSObject

/// Presents the share sheet for `fileURL` over `presenter`, or over the topmost controller.
+ (void)presentInstallForFileURL:(NSURL *)fileURL fromViewController:(nullable UIViewController *)presenter;


@end

NS_ASSUME_NONNULL_END
