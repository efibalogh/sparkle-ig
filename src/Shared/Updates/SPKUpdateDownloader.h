//  SPKUpdateDownloader.h
//  Downloads a verified release IPA for sideloaded installs and checks it against the signed feed.
//
//  The download runs in a background URL session, so it keeps going while Instagram is suspended
//  or ended by the system, and resumes after a dropped connection instead of starting over. A
//  force quit from the app switcher makes iOS cancel it; the bytes so far are kept for a resume. When it lands, the
//  file must have the exact size and SHA-256 the signed feed lists (SPKUpdateFeed); anything else
//  is deleted, so a file reported as ready is always byte-for-byte the published release.
//
//  Files live in Library/Caches/SparkleUpdate. iOS may purge Caches under storage pressure, which
//  is fine: a missing file only means downloading again. A finished file is kept until the user
//  updates, a newer release replaces it, or it is discarded.

#import <Foundation/Foundation.h>

@class SPKUpdateBuild;

NS_ASSUME_NONNULL_BEGIN

/// Posted on the main thread when the state changes, and at most a few times a second while
/// downloading as progress moves.
FOUNDATION_EXPORT NSNotificationName const SPKUpdateDownloaderStateDidChangeNotification;

FOUNDATION_EXPORT NSErrorDomain const SPKUpdateDownloadErrorDomain;

typedef NS_ERROR_ENUM(SPKUpdateDownloadErrorDomain, SPKUpdateDownloadError){
    SPKUpdateDownloadErrorUnsupported = 1, // jailbreak installs update through the package manager
    SPKUpdateDownloadErrorInsufficientStorage,
    SPKUpdateDownloadErrorNetwork,      // the transfer failed; the underlying error is attached
    SPKUpdateDownloadErrorHTTPStatus,   // the server answered with something other than the file
    SPKUpdateDownloadErrorSizeMismatch, // the file is not the size the signed feed lists
    SPKUpdateDownloadErrorHashMismatch, // the file does not hash to what the signed feed lists
    SPKUpdateDownloadErrorFileSystem,   // the file could not be moved, read or kept
};

typedef NS_ENUM(NSInteger, SPKUpdateDownloadState) {
    SPKUpdateDownloadStateIdle = 0,
    SPKUpdateDownloadStateDownloading,
    /// Stopped with the bytes so far kept; starting the same build again picks up from there.
    SPKUpdateDownloadStatePaused,
    SPKUpdateDownloadStateVerifying,
    SPKUpdateDownloadStateReady,
    SPKUpdateDownloadStateFailed,
};

@interface SPKUpdateDownloader : NSObject

+ (instancetype)sharedDownloader;

/// Main thread only, like every member below.
@property (nonatomic, readonly) SPKUpdateDownloadState state;
@property (nonatomic, readonly) int64_t bytesReceived;
@property (nonatomic, readonly) int64_t bytesExpected;
/// 0 to 1; meaningful while downloading or paused.
@property (nonatomic, readonly) double progress;
/// Why the last attempt stopped, for Paused and Failed. Diagnostic: not user-facing copy.
@property (nonatomic, readonly, nullable) NSError *lastError;
/// The release version being downloaded, or ready.
@property (nonatomic, readonly, nullable) NSString *version;
/// The verified IPA, only in the Ready state.
@property (nonatomic, readonly, nullable) NSURL *readyFileURL;

/// Downloads `build` of release `version`. Resumes when the bytes of this same build are kept from
/// an earlier attempt, does nothing while it is already downloading or ready, and replaces any
/// other build's download. Fails right away on a jailbreak install or without room for the file.
- (void)startDownloadOfBuild:(SPKUpdateBuild *)build version:(NSString *)version;

/// Stops the transfer and keeps what has arrived, for a later resume.
- (void)pause;

/// Stops any transfer and deletes everything downloaded.
- (void)discard;

/// Once per launch: reattaches to a download still running in the system, and drops a download
/// that the installed or announced version has made obsolete. Costs one defaults read when no
/// download was ever started.
+ (void)restoreIfNeeded;

/// For the app delegate's `application:handleEventsForBackgroundURLSession:completionHandler:`.
/// Returns NO for a session that is not Sparkle's, which the app must then handle itself.
+ (BOOL)handleEventsForBackgroundURLSession:(NSString *)identifier completionHandler:(void (^)(void))completionHandler;

@end

NS_ASSUME_NONNULL_END
