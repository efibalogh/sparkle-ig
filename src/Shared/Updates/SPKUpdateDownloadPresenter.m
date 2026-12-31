//  SPKUpdateDownloadPresenter.m

#import "SPKUpdateDownloadPresenter.h"

#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>

#import "../../Utils.h"
#import "../Downloads/SPKDownloadBackgroundKeeper.h"
#import "../UI/SPKNotificationCenter.h"
#import "SPKStrings.h"
#import "SPKUpdateChecker.h"
#import "SPKUpdateDownloader.h"
#import "SPKUpdateFeed.h"
#import "SPKUpdateInstaller.h"

// Main thread only.
static SPKNotificationPillView *sSPKPill;
// The pill's close action while it shows this download. The progress pill is shared with media
// downloads, which install their own close action when they take it over; a different one means
// the pill is no longer this download's to update.
static void (^sSPKPillCancel)(void);
static SPKUpdateDownloadState sSPKLastState = SPKUpdateDownloadStateIdle;
// The last pill this presenter made, to tell it apart from a pill another flow is showing.
static __weak SPKNotificationPillView *sSPKOwnPillRef;
// Bumped when the user closes the pill while the feed is still being checked, so that check's
// answer is dropped instead of starting a download nobody wants any more.
static NSUInteger sSPKAttempt;
// An outcome reached while the app was not active, shown once it is: a pill or toast posted in
// the background would time out unseen, and the success pill is how the update gets installed.
static dispatch_block_t sSPKDeferredReport;
// One system notification at a time: a newer outcome replaces the one before.
static NSString *const kSPKUpdateNotificationIdentifier = @"com.sparkle.update-download.outcome";
static NSString *const kSPKUpdateNotificationMarker = @"spk_update_download";

@implementation SPKUpdateDownloadPresenter

+ (nullable SPKNotificationPillView *)ownedPill {
    SPKNotificationPillView *pill = sSPKPill;
    if (!pill || !pill.superview || pill.isDismissing || (sSPKPillCancel && pill.onCancel && pill.onCancel != sSPKPillCancel)) {
        sSPKPill = nil;
        return nil;
    }
    return pill;
}

+ (NSString *)displayVersion {
    NSString *version = [SPKUpdateDownloader sharedDownloader].version ?: [SPKUpdateChecker latestKnownVersion];
    return [SPKUpdateChecker displayVersion:version ?: @""];
}

/// Starts a progress pill for this download, or takes back its own. A progress pill another flow
/// is showing (a media download) is left alone: that flow keeps writing to it, so this download
/// runs without one and reports how it ends with a toast.
+ (nullable SPKNotificationPillView *)beginPillWithTitle:(NSString *)title {
    SPKNotificationPillView *own = sSPKOwnPillRef;
    BOOL ownOnScreen = own && own.superview && !own.isDismissing && (!own.onCancel || own.onCancel == sSPKPillCancel);
    if ([[SPKNotificationCenter shared] isShowingProgressPill] && !ownOnScreen) {
        sSPKPill = nil;
        return nil;
    }
    if (!sSPKPillCancel) {
        sSPKPillCancel = [^{
            SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
            if (downloader.state == SPKUpdateDownloadStateDownloading) {
                [downloader pause];
                return;
            }
            // Still checking the feed: forget that check and close the pill.
            sSPKAttempt++;
            [sSPKPill dismiss];
            sSPKPill = nil;
        } copy];
    }
    sSPKPill = SPKNotifyProgress(kSPKNotificationSparkleUpdateDownload, title, sSPKPillCancel);
    // Taps set by whichever flow showed this pill before must not carry over.
    sSPKPill.onTapWhenCompleted = nil;
    sSPKPill.onTapWhenProgress = nil;
    sSPKPill.onRetry = nil;
    sSPKOwnPillRef = sSPKPill;
    return sSPKPill;
}

/// Runs `report` now if the app is active, otherwise once it becomes active, and then posts a
/// system notification so the user knows to come back. Only the latest outcome is kept.
+ (void)report:(dispatch_block_t)report notificationTitle:(NSString *)title body:(NSString *)body {
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        sSPKDeferredReport = nil;
        report();
    } else {
        sSPKDeferredReport = [report copy];
        [self postSystemNotificationWithTitle:title body:body];
    }
}

/// Never asks for permission: Instagram nearly always has it, and when it does not the outcome
/// still shows as a pill on return.
+ (void)postSystemNotificationWithTitle:(NSString *)title body:(NSString *)body {
    UNMutableNotificationContent *content = [UNMutableNotificationContent new];
    content.title = title;
    content.body = body;
    content.sound = UNNotificationSound.defaultSound;
    content.userInfo = @{kSPKUpdateNotificationMarker : @YES};
    UNNotificationRequest *request = [UNNotificationRequest requestWithIdentifier:kSPKUpdateNotificationIdentifier content:content trigger:nil];
    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:request
                                                        withCompletionHandler:^(NSError *error) {
                                                            if (error)
                                                                SPKLog(@"Update", @"Download notification not posted: %@", error.localizedDescription);
                                                            else
                                                                SPKLog(@"Update", @"Posted the download notification");
                                                        }];
}

/// The pill takes over once the app is open, and an outcome that no longer applies must not stay
/// on the lock screen.
+ (void)removeSystemNotification {
    UNUserNotificationCenter *center = UNUserNotificationCenter.currentNotificationCenter;
    [center removeDeliveredNotificationsWithIdentifiers:@[ kSPKUpdateNotificationIdentifier ]];
    [center removePendingNotificationRequestsWithIdentifiers:@[ kSPKUpdateNotificationIdentifier ]];
}

+ (BOOL)handleNotificationTapWithUserInfo:(nullable NSDictionary *)userInfo {
    if (![userInfo isKindOfClass:NSDictionary.class] || ![userInfo[kSPKUpdateNotificationMarker] boolValue])
        return NO;
    // The tap acts instead of the pill that was waiting for the app to open.
    sSPKDeferredReport = nil;
    [self startObserving];
    // A tap can launch the app before the launch path has restored the download; restoring is
    // safe to repeat.
    [SPKUpdateDownloader restoreIfNeeded];
    void (^act)(void) = ^{
        // Short wait so the app has a window to present the share sheet from. Downloaded installs it,
        // anything else downloads or resumes it again.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [SPKUpdateDownloadPresenter downloadLatestUpdate];
        });
    };
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        act();
        return YES;
    }
    __block id observer = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                                                                          object:nil
                                                                           queue:NSOperationQueue.mainQueue
                                                                      usingBlock:^(__unused NSNotification *note) {
                                                                          [NSNotificationCenter.defaultCenter removeObserver:observer];
                                                                          observer = nil;
                                                                          act();
                                                                      }];
    return YES;
}

+ (void)downloadLatestUpdate {
    [self startObserving];
    SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
    // Already downloaded and checked for the release on offer: straight to installing it.
    NSString *latest = [SPKUpdateChecker latestKnownVersion];
    if (downloader.state == SPKUpdateDownloadStateReady && latest && [downloader.version isEqualToString:latest]) {
        [self installReadyDownload];
        return;
    }
    if (downloader.state == SPKUpdateDownloadStateDownloading || downloader.state == SPKUpdateDownloadStateVerifying) {
        if (![self ownedPill])
            [self beginPillWithTitle:[NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_PROGRESS_FORMAT"), [self displayVersion]]];
        [self render];
        return;
    }

    SPKNotificationPillView *pill = [self beginPillWithTitle:SPKL(@"UPDATE_DOWNLOAD_PREPARING_PROGRESS")];
    [pill setProgressIndeterminate:YES];
    NSUInteger attempt = ++sSPKAttempt;
    [SPKUpdateChecker fetchVerifiedBuildWithCompletion:^(SPKUpdateBuild *build, NSError *error) {
        if (attempt != sSPKAttempt)
            return; // closed while checking
        if (!build) {
            [self reportFeedError:error];
            return;
        }
        NSString *version = [SPKUpdateChecker latestKnownVersion];
        if (!version)
            return;
        // A start that fails at once (no room again, on a retry) must still read as news.
        sSPKLastState = SPKUpdateDownloadStateIdle;
        [downloader startDownloadOfBuild:build version:version];
    }];
}

/// Opens the install handoff for the verified file. One purged from Caches since is downloaded again.
+ (void)installReadyDownload {
    SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
    NSURL *file = downloader.readyFileURL;
    if (!file || ![NSFileManager.defaultManager fileExistsAtPath:file.path]) {
        [downloader discard];
        [self downloadLatestUpdate];
        return;
    }
    [[self ownedPill] dismiss];
    sSPKPill = nil;
    [SPKUpdateInstaller presentInstallForFileURL:file fromViewController:nil];
}

+ (void)startObserving {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [NSNotificationCenter.defaultCenter addObserverForName:SPKUpdateDownloaderStateDidChangeNotification
                                                        object:nil
                                                         queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *note) {
                                                        [self render];
                                                    }];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                                                        object:nil
                                                         queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *note) {
                                                        [SPKUpdateDownloadPresenter removeSystemNotification];
                                                        dispatch_block_t report = sSPKDeferredReport;
                                                        sSPKDeferredReport = nil;
                                                        if (report)
                                                            report();
                                                    }];
    });
}

#pragma mark - Rendering

+ (void)render {
    SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
    SPKUpdateDownloadState state = downloader.state;
    SPKUpdateDownloadState previous = sSPKLastState;
    sSPKLastState = state;
    BOOL changed = state != previous;
    // Ready or Failed found on launch is not news: only a download seen running reports how it ended.
    BOOL wasRunning = previous == SPKUpdateDownloadStateDownloading || previous == SPKUpdateDownloadStateVerifying;
    SPKNotificationPillView *pill = [self ownedPill];

    switch (state) {
    case SPKUpdateDownloadStateIdle:
        if (changed)
            [self removeSystemNotification]; // installed, deleted or superseded
        if (pill && changed)
            [pill dismiss];
        sSPKPill = nil;
        break;

    case SPKUpdateDownloadStateDownloading:
        if (!pill)
            break; // running in the background without a pill: reported when it ends
        if (changed) {
            [pill updateProgressTitle:[NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_PROGRESS_FORMAT"), [self displayVersion]] subtitle:nil];
            pill.cancellable = YES;
        }
        [pill setProgress:(float)downloader.progress bytesWritten:downloader.bytesReceived totalBytesExpected:downloader.bytesExpected animated:YES];
        break;

    case SPKUpdateDownloadStateVerifying:
        if (!pill || !changed)
            break;
        [pill updateProgressTitle:SPKL(@"UPDATE_DOWNLOAD_VERIFYING_PROGRESS") subtitle:nil];
        // Hashing cannot stop partway, and it takes a moment.
        pill.cancellable = NO;
        [pill setProgressIndeterminate:YES];
        break;

    case SPKUpdateDownloadStateReady: {
        if (!changed || !wasRunning)
            break;
        NSString *readyTitle = [NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_READY_FORMAT"), [self displayVersion]];
        [self report:^{
            // With Downloads & Saves set to Haptic Only or Off there is no pill or toast to tap,
            // so the install step opens by itself rather than the button seeming to do nothing.
            if (!SPKNotificationIsEnabled(kSPKNotificationSparkleUpdateDownload)) {
                [SPKUpdateDownloadPresenter installReadyDownload];
                return;
            }
            NSString *title = [NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_READY_FORMAT"), [SPKUpdateDownloadPresenter displayVersion]];
            NSString *subtitle = SPKL(@"UPDATE_DOWNLOAD_TAP_INSTALL_SUBTITLE");
            SPKNotificationPillView *readyPill = [SPKUpdateDownloadPresenter ownedPill];
            if (readyPill) {
                readyPill.onTapWhenCompleted = ^{
                    [SPKUpdateDownloadPresenter installReadyDownload];
                };
                [readyPill showSuccessWithTitle:title subtitle:subtitle icon:nil];
            } else {
                SPKNotifyTappable(kSPKNotificationSparkleUpdateDownload, title, subtitle, @"circle_check_filled", SPKNotificationToneSuccess, ^{
                    [SPKUpdateDownloadPresenter installReadyDownload];
                });
            }
            sSPKPill = nil;
        }
            notificationTitle:readyTitle
                         body:SPKL(@"UPDATE_DOWNLOAD_TAP_INSTALL_SUBTITLE")];
        break;
    }

    case SPKUpdateDownloadStatePaused:
        // A drop is news even when this launch never saw the download run: a background relaunch
        // can end it before any state was reported.
        if (!changed || !(wasRunning || downloader.lastError))
            break;
        if (downloader.lastError) {
            // The connection dropped; the bytes so far are kept and a retry resumes from them.
            [self report:^{
                [SPKUpdateDownloadPresenter reportFailureWithTitle:SPKL(@"UPDATE_DOWNLOAD_INTERRUPTED_TITLE")
                                                             retry:YES
                                                              pill:[SPKUpdateDownloadPresenter ownedPill]];
            }
                notificationTitle:[self failedNotificationTitle]
                             body:SPKL(@"UPDATE_DOWNLOAD_NOTIFICATION_RETRY_BODY")];
        } else if (pill) {
            [pill showInfoWithTitle:SPKL(@"UPDATE_DOWNLOAD_PAUSED_TITLE") subtitle:nil icon:nil];
            sSPKPill = nil;
        }
        break;

    case SPKUpdateDownloadStateFailed: {
        if (!changed)
            break;
        NSError *error = downloader.lastError;
        if (error.code == SPKUpdateDownloadErrorUnsupported)
            break; // never offered on jailbreak installs
        NSString *title = SPKL(@"UPDATE_DOWNLOAD_FAILED_TITLE");
        if (error.code == SPKUpdateDownloadErrorInsufficientStorage)
            title = SPKL(@"UPDATE_DOWNLOAD_STORAGE_TITLE");
        else if (error.code == SPKUpdateDownloadErrorSizeMismatch || error.code == SPKUpdateDownloadErrorHashMismatch)
            title = SPKL(@"UPDATE_DOWNLOAD_MISMATCH_TITLE");
        [self report:^{
            [SPKUpdateDownloadPresenter reportFailureWithTitle:title retry:YES pill:[SPKUpdateDownloadPresenter ownedPill]];
        }
            notificationTitle:[self failedNotificationTitle]
                         body:SPKL(@"UPDATE_DOWNLOAD_NOTIFICATION_RETRY_BODY")];
        break;
    }
    }

    // Keeps Instagram running after the user leaves it, like media downloads, so the outcome is
    // seen and announced as it happens. Without it, a host that is not woken for the background
    // session (LiveContainer) only learns of it on return. Released last, so a notification
    // posted above is handed to the system before the app may suspend.
    [SPKDownloadBackgroundKeeper.shared setUpdateDownloadActive:state == SPKUpdateDownloadStateDownloading ||
                                                                state == SPKUpdateDownloadStateVerifying];
}

+ (NSString *)failedNotificationTitle {
    return [NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_NOTIFICATION_FAILED_TITLE_FORMAT"), [self displayVersion]];
}

+ (void)reportFeedError:(NSError *)error {
    SPKNotificationPillView *pill = [self ownedPill];
    if (error.code == SPKUpdateFeedErrorIncompatibleOS) {
        // Retrying cannot help; the device needs a newer iOS first.
        NSString *version = error.userInfo[SPKUpdateFeedRequiredOSVersionKey] ?: @"";
        [self reportFailureWithTitle:[NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_NEEDS_IOS_FORMAT"), version] retry:NO pill:pill];
        return;
    }
    [self reportFailureWithTitle:SPKL(@"UPDATE_DOWNLOAD_VERIFY_FAILED_TITLE") retry:YES pill:pill];
}

+ (void)reportFailureWithTitle:(NSString *)title retry:(BOOL)retry pill:(nullable SPKNotificationPillView *)pill {
    if (pill) {
        // With no subtitle the pill adds its own "tap to retry" hint.
        pill.onRetry = retry ? ^{
            [SPKUpdateDownloadPresenter downloadLatestUpdate];
        }
                             : nil;
        [pill showErrorWithTitle:title subtitle:nil icon:nil];
    } else if (retry) {
        SPKNotifyTappable(kSPKNotificationSparkleUpdateDownload, title, nil, @"error_filled", SPKNotificationToneError, ^{
            [SPKUpdateDownloadPresenter downloadLatestUpdate];
        });
    } else {
        SPKNotify(kSPKNotificationSparkleUpdateDownload, title, nil, @"error_filled", SPKNotificationToneError);
    }
    sSPKPill = nil;
}

@end
