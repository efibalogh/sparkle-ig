//  SPKUpdateDownloadPresenter.h
//  Reports the update download through Sparkle's notification pill.
//
//  A download the user starts gets a progress pill: the version and bytes while downloading, a
//  spinner while the file is checked, then Downloaded, or the reason it stopped with a tap to
//  retry. Closing the pill pauses the download. A download that finishes or fails with no pill on
//  screen (it carried on in the background, or after a relaunch) reports with a toast instead.
//  Errors always show; everything else follows the Downloads notification setting.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SPKUpdateDownloadPresenter : NSObject

/// Verifies the latest announced release's feed, then downloads, or resumes, the IPA for this
/// install, with a progress pill throughout. While a download is already running it only brings
/// its pill back.
+ (void)downloadLatestUpdate;

/// Once per launch, before the downloader restores: reports a download that finishes without a
/// pill on screen.
+ (void)startObserving;

@end

NS_ASSUME_NONNULL_END
