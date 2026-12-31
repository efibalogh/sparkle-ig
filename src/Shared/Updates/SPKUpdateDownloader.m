//  SPKUpdateDownloader.m

#import "SPKUpdateDownloader.h"
#import <CommonCrypto/CommonDigest.h>
#import <QuartzCore/QuartzCore.h>

#import "../../Settings/SPKSetting.h"
#import "../../Tweak.h"
#import "../../Utils.h"
#import "SPKUpdateChecker.h"
#import "SPKUpdateFeed.h"

NSNotificationName const SPKUpdateDownloaderStateDidChangeNotification = @"SPKUpdateDownloaderStateDidChangeNotification";
NSErrorDomain const SPKUpdateDownloadErrorDomain = @"SPKUpdateDownloadErrorDomain";

// What is being downloaded, or is ready: {version, url, name, size, sha256 (hex), ready}. The
// expected size and hash come from the signed feed and are what the finished file is checked
// against, also after a relaunch in the background when the feed is not at hand.
static NSString *const kSPKDownloadRecordKey = @"app_update_download";
static NSString *const kSPKDirectoryName = @"SparkleUpdate";
static NSString *const kSPKResumeDataName = @"resume.data";
static NSString *const kSPKPartialExtension = @"download";

// Room for the file itself and for the copy the signing app makes when it is handed over, plus
// slack so the download cannot be what fills the device.
static const int64_t kSPKFreeSpaceMargin = 256LL * 1024 * 1024;
static const CFTimeInterval kSPKProgressPostInterval = 0.25;
static const NSUInteger kSPKHashChunkSize = 4 * 1024 * 1024;

static NSError *SPKUpdateDownloadMakeError(SPKUpdateDownloadError code, NSString *reason, NSError *underlying) {
    // Diagnostic only: shown in logs and dev builds, never as user-facing copy.
    NSMutableDictionary *info = [NSMutableDictionary dictionaryWithObject:reason forKey:NSDebugDescriptionErrorKey];
    if (underlying)
        info[NSUnderlyingErrorKey] = underlying;
    return [NSError errorWithDomain:SPKUpdateDownloadErrorDomain code:code userInfo:info];
}

static NSString *SPKHexString(NSData *data) {
    NSMutableString *hex = [NSMutableString stringWithCapacity:data.length * 2];
    const uint8_t *bytes = data.bytes;
    for (NSUInteger i = 0; i < data.length; i++)
        [hex appendFormat:@"%02x", bytes[i]];
    return hex;
}

static NSString *SPKSessionIdentifier(void) {
    // Constant, never derived from the bundle ID: a relaunch must find the same session, and the
    // bundle ID a sideloaded app reports is not guaranteed stable. The system already keeps every
    // app's background sessions apart.
    return @"com.sparkle.update-download";
}

/// Streams the file through SHA-256, so a 400 MB IPA never sits in memory.
static NSData *SPKSHA256OfFile(NSURL *url, NSError **error) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:url error:error];
    if (!handle)
        return nil;
    CC_SHA256_CTX context;
    CC_SHA256_Init(&context);
    while (YES) {
        @autoreleasepool {
            NSData *chunk = [handle readDataUpToLength:kSPKHashChunkSize error:error];
            if (!chunk) {
                [handle closeAndReturnError:NULL];
                return nil;
            }
            if (chunk.length == 0)
                break;
            CC_SHA256_Update(&context, chunk.bytes, (CC_LONG)chunk.length);
        }
    }
    [handle closeAndReturnError:NULL];
    NSMutableData *digest = [NSMutableData dataWithLength:CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(digest.mutableBytes, &context);
    return digest;
}

@interface SPKUpdateDownloader () <NSURLSessionDownloadDelegate>
@property (nonatomic, readwrite) SPKUpdateDownloadState state;
@property (nonatomic, readwrite) int64_t bytesReceived;
@property (nonatomic, readwrite) int64_t bytesExpected;
@property (nonatomic, readwrite, nullable) NSError *lastError;
@end

@implementation SPKUpdateDownloader {
    NSURLSession *_session;
    // The transfer in flight, or nil. Callbacks from any other task (one replaced or paused a
    // moment ago) are ignored, except right after a relaunch, before it is known again.
    NSURLSessionDownloadTask *_task;
    // YES from a launch until the user starts, pauses or discards: while set, a callback for the
    // recorded build adopts its task even though `_task` is nil.
    BOOL _adoptsRelaunchedTask;
    CFTimeInterval _lastProgressPost;
    void (^_backgroundEventsCompletion)(void);
}

+ (instancetype)sharedDownloader {
    static SPKUpdateDownloader *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [SPKUpdateDownloader new];
    });
    return shared;
}

#pragma mark - Storage

+ (NSURL *)directoryURL {
    NSURL *caches = [NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
    return [caches URLByAppendingPathComponent:kSPKDirectoryName isDirectory:YES];
}

+ (NSURL *)resumeDataURL {
    return [[self directoryURL] URLByAppendingPathComponent:kSPKResumeDataName];
}

+ (nullable NSDictionary *)record {
    id record = [NSUserDefaults.standardUserDefaults objectForKey:kSPKDownloadRecordKey];
    if (![record isKindOfClass:[NSDictionary class]])
        return nil;
    for (NSString *key in @[ @"version", @"url", @"name", @"sha256" ]) {
        if (![record[key] isKindOfClass:[NSString class]] || ![record[key] length])
            return nil;
    }
    if (![record[@"size"] isKindOfClass:[NSNumber class]] || [record[@"name"] containsString:@"/"])
        return nil;
    return record;
}

+ (void)setRecord:(nullable NSDictionary *)record {
    if (record)
        [NSUserDefaults.standardUserDefaults setObject:record forKey:kSPKDownloadRecordKey];
    else
        [NSUserDefaults.standardUserDefaults removeObjectForKey:kSPKDownloadRecordKey];
}

+ (NSURL *)fileURLForRecord:(NSDictionary *)record {
    return [[self directoryURL] URLByAppendingPathComponent:record[@"name"]];
}

+ (void)removeAllFiles {
    [NSFileManager.defaultManager removeItemAtURL:[self directoryURL] error:NULL];
}

+ (BOOL)ensureDirectory {
    return [NSFileManager.defaultManager createDirectoryAtURL:[self directoryURL] withIntermediateDirectories:YES attributes:nil error:NULL];
}

+ (unsigned long long)sizeOfFileAtURL:(NSURL *)url {
    NSNumber *size = nil;
    [url getResourceValue:&size forKey:NSURLFileSizeKey error:NULL];
    return size.unsignedLongLongValue;
}

+ (BOOL)hasRoomForSize:(unsigned long long)size available:(int64_t *)availableOut {
    [self ensureDirectory];
    NSNumber *available = nil;
    [[self directoryURL] getResourceValue:&available forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:NULL];
    if (!available)
        return YES; // unknown: let the transfer itself fail if it must
    if (availableOut)
        *availableOut = available.longLongValue;
    return available.longLongValue >= (int64_t)size * 2 + kSPKFreeSpaceMargin;
}

#pragma mark - State

- (double)progress {
    return self.bytesExpected > 0 ? MIN(1.0, (double)self.bytesReceived / (double)self.bytesExpected) : 0.0;
}

- (nullable NSString *)version {
    return [SPKUpdateDownloader record][@"version"];
}

- (nullable NSURL *)readyFileURL {
    NSDictionary *record = [SPKUpdateDownloader record];
    return self.state == SPKUpdateDownloadStateReady && record ? [SPKUpdateDownloader fileURLForRecord:record] : nil;
}

- (void)postChange {
    _lastProgressPost = CACurrentMediaTime();
    [NSNotificationCenter.defaultCenter postNotificationName:SPKUpdateDownloaderStateDidChangeNotification object:self];
    [NSNotificationCenter.defaultCenter postNotificationName:SPKSettingAccessoryTextDidChangeNotification object:nil];
}

- (void)moveToState:(SPKUpdateDownloadState)state error:(nullable NSError *)error {
    if (error)
        SPKLog(@"Update", @"Download stopped: %@ %ld %@", error.domain, (long)error.code, error.userInfo[NSDebugDescriptionErrorKey]);
    self.state = state;
    self.lastError = error;
    [self postChange];
}

- (NSURLSession *)session {
    if (!_session) {
        NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration backgroundSessionConfigurationWithIdentifier:SPKSessionIdentifier()];
        // Started by the user, who is waiting on it: not left to the system's convenience.
        configuration.discretionary = NO;
        configuration.sessionSendsLaunchEvents = YES;
        configuration.allowsCellularAccess = YES;
        configuration.timeoutIntervalForResource = 24 * 60 * 60;
        configuration.HTTPAdditionalHeaders = @{@"User-Agent" : [NSString stringWithFormat:@"Sparkle/%@", SPKVersionString]};
        // The main queue keeps every callback in step with the state above. None of them does
        // heavy work there: the finished file is moved (a rename) and hashed off the main thread.
        _session = [NSURLSession sessionWithConfiguration:configuration delegate:self delegateQueue:NSOperationQueue.mainQueue];
    }
    return _session;
}

#pragma mark - Control

- (void)startDownloadOfBuild:(SPKUpdateBuild *)build version:(NSString *)version {
    if ([SPKUpdateChecker isJailbreakInstall]) {
        [self moveToState:SPKUpdateDownloadStateFailed
                    error:SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorUnsupported, @"jailbreak install", nil)];
        return;
    }
    NSString *sha256 = SPKHexString(build.sha256);
    NSDictionary *record = [SPKUpdateDownloader record];
    BOOL sameBuild = record && [record[@"url"] isEqualToString:build.URL.absoluteString] && [record[@"sha256"] isEqualToString:sha256] &&
                     [record[@"version"] isEqualToString:version];
    if (sameBuild && (self.state == SPKUpdateDownloadStateDownloading || self.state == SPKUpdateDownloadStateVerifying))
        return;
    if (sameBuild && self.state == SPKUpdateDownloadStateReady && self.readyFileURL &&
        [SPKUpdateDownloader sizeOfFileAtURL:self.readyFileURL] == build.size)
        return;

    _adoptsRelaunchedTask = NO;
    if (!sameBuild) {
        [_task cancel];
        _task = nil;
        [SPKUpdateDownloader removeAllFiles];
    }
    int64_t available = -1;
    if (![SPKUpdateDownloader hasRoomForSize:build.size available:&available]) {
        NSString *reason = [NSString stringWithFormat:@"%lld bytes free, %llu needed", available, build.size * 2 + kSPKFreeSpaceMargin];
        [self moveToState:SPKUpdateDownloadStateFailed error:SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorInsufficientStorage, reason, nil)];
        return;
    }
    if (![SPKUpdateDownloader ensureDirectory]) {
        [self moveToState:SPKUpdateDownloadStateFailed error:SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorFileSystem, @"cannot create the folder", nil)];
        return;
    }

    [SPKUpdateDownloader setRecord:@{
        @"version" : version,
        @"url" : build.URL.absoluteString,
        @"name" : build.fileName,
        @"size" : @(build.size),
        @"sha256" : sha256,
        @"ready" : @NO,
    }];

    NSURL *resumeURL = [SPKUpdateDownloader resumeDataURL];
    NSData *resumeData = sameBuild ? [NSData dataWithContentsOfURL:resumeURL] : nil;
    [NSFileManager.defaultManager removeItemAtURL:resumeURL error:NULL];
    NSURLSessionDownloadTask *task = resumeData ? [self.session downloadTaskWithResumeData:resumeData] : nil;
    if (!task)
        task = [self.session downloadTaskWithURL:build.URL];
    // Ties the task to its record across relaunches, when the task object is all there is.
    task.taskDescription = build.URL.absoluteString;
    task.countOfBytesClientExpectsToReceive = (int64_t)build.size;
    _task = task;
    // A transfer the system kept running from before a relaunch, not yet reattached, would
    // otherwise download alongside this one.
    [self cancelTasksExcept:task];
    if (!resumeData)
        self.bytesReceived = 0;
    self.bytesExpected = (int64_t)build.size;
    SPKLog(@"Update", @"Downloading %@ (%@)", build.fileName, resumeData ? @"resumed" : @"from the start");
    [task resume];
    [self moveToState:SPKUpdateDownloadStateDownloading error:nil];
}

- (void)pause {
    if (self.state != SPKUpdateDownloadStateDownloading || !_task)
        return;
    NSURLSessionDownloadTask *task = _task;
    _task = nil;
    _adoptsRelaunchedTask = NO;
    [task cancelByProducingResumeData:^(NSData *resumeData) {
        // The cancellation also reaches didCompleteWithError with the same data; whichever runs
        // first leaves the file in place.
        if (resumeData && [SPKUpdateDownloader ensureDirectory])
            [resumeData writeToURL:[SPKUpdateDownloader resumeDataURL] atomically:YES];
    }];
    [self moveToState:SPKUpdateDownloadStatePaused error:nil];
}

- (void)discard {
    [_task cancel];
    _task = nil;
    _adoptsRelaunchedTask = NO;
    // Also reaches a transfer the system kept from before a relaunch: creating the session is
    // what makes it visible.
    [self cancelTasksExcept:nil];
    [SPKUpdateDownloader setRecord:nil];
    [SPKUpdateDownloader removeAllFiles];
    self.bytesReceived = 0;
    self.bytesExpected = 0;
    [self moveToState:SPKUpdateDownloadStateIdle error:nil];
}

/// Cancels every task in the session but `keep`, including ones from before a relaunch that
/// `_task` has never held.
- (void)cancelTasksExcept:(nullable NSURLSessionTask *)keep {
    [self.session getAllTasksWithCompletionHandler:^(NSArray<__kindof NSURLSessionTask *> *tasks) {
        for (NSURLSessionTask *task in tasks) {
            if (task != keep)
                [task cancel];
        }
    }];
}

#pragma mark - Launch

+ (void)restoreIfNeeded {
    NSDictionary *record = [self record];
    if (!record) {
        // Never started, or a malformed record: nothing to reattach, and nothing worth keeping.
        if ([NSUserDefaults.standardUserDefaults objectForKey:kSPKDownloadRecordKey]) {
            [self setRecord:nil];
            [self removeAllFiles];
        }
        return;
    }
    SPKUpdateDownloader *downloader = [self sharedDownloader];
    NSString *version = record[@"version"];
    NSString *latest = [SPKUpdateChecker latestKnownVersion];
    BOOL installed = [SPKUpdateChecker compareVersion:version toVersion:[SPKUpdateChecker installedVersion]] != NSOrderedDescending;
    BOOL superseded = latest && [SPKUpdateChecker compareVersion:latest toVersion:version] == NSOrderedDescending;
    if (installed || superseded) {
        SPKLog(@"Update", @"Dropping the %@ download (%@)", version, installed ? @"installed" : @"superseded");
        [downloader discard];
        return;
    }

    downloader.bytesExpected = [record[@"size"] longLongValue];
    if ([record[@"ready"] boolValue]) {
        NSURL *file = [self fileURLForRecord:record];
        if ([self sizeOfFileAtURL:file] == [record[@"size"] unsignedLongLongValue]) {
            downloader.bytesReceived = downloader.bytesExpected;
            [downloader moveToState:SPKUpdateDownloadStateReady error:nil];
        } else {
            // Purged from Caches by the system: download again when asked.
            [downloader discard];
        }
        return;
    }

    if (downloader.state != SPKUpdateDownloadStateIdle)
        return; // the background relaunch path is already handling it
    downloader->_adoptsRelaunchedTask = YES;
    [downloader.session getAllTasksWithCompletionHandler:^(NSArray<__kindof NSURLSessionTask *> *tasks) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [downloader reattachToTasks:tasks record:record];
        });
    }];
}

- (void)reattachToTasks:(NSArray<NSURLSessionTask *> *)tasks record:(NSDictionary *)record {
    if (_task || self.state != SPKUpdateDownloadStateIdle)
        return; // started, finished or failed from a callback in the meantime
    for (NSURLSessionTask *task in tasks) {
        if (![task isKindOfClass:[NSURLSessionDownloadTask class]])
            continue;
        if (task.state == NSURLSessionTaskStateRunning && [task.taskDescription isEqualToString:record[@"url"]]) {
            _task = (NSURLSessionDownloadTask *)task;
            self.bytesReceived = task.countOfBytesReceived;
            SPKLog(@"Update", @"Reattached to the %@ download", record[@"version"]);
            [self moveToState:SPKUpdateDownloadStateDownloading error:nil];
            return;
        }
        [task cancel]; // a leftover from an earlier build
    }
    // Fully downloaded, but the app was suspended or ended before the hash finished.
    NSURL *final = [SPKUpdateDownloader fileURLForRecord:record];
    NSURL *partial = [final URLByAppendingPathExtension:kSPKPartialExtension];
    if ([SPKUpdateDownloader sizeOfFileAtURL:partial] == [record[@"size"] unsignedLongLongValue]) {
        _adoptsRelaunchedTask = NO;
        self.bytesReceived = self.bytesExpected;
        [self moveToState:SPKUpdateDownloadStateVerifying error:nil];
        [self verifyFileAtURL:partial finalURL:final record:record];
        return;
    }
    if ([NSFileManager.defaultManager fileExistsAtPath:[SPKUpdateDownloader resumeDataURL].path])
        [self moveToState:SPKUpdateDownloadStatePaused error:nil];
    // Otherwise a cancellation carrying resume data may still be on its way to
    // didCompleteWithError; with none, the state stays Idle and the next start begins afresh.
}

+ (BOOL)handleEventsForBackgroundURLSession:(NSString *)identifier completionHandler:(void (^)(void))completionHandler {
    if (![identifier isEqualToString:SPKSessionIdentifier()])
        return NO;
    SPKUpdateDownloader *downloader = [self sharedDownloader];
    downloader->_backgroundEventsCompletion = [completionHandler copy];
    if (!downloader->_task && downloader.state == SPKUpdateDownloadStateIdle)
        downloader->_adoptsRelaunchedTask = YES;
    // Recreating the session with the same identifier is what delivers the pending events.
    (void)downloader.session;
    return YES;
}

#pragma mark - NSURLSessionDownloadDelegate

/// Whether a callback belongs to the current download. After a relaunch the task object is not
/// known yet, so the description written at start is what identifies it.
- (BOOL)ownsTask:(NSURLSessionTask *)task record:(NSDictionary *)record {
    if (!record || [record[@"ready"] boolValue] || ![task.taskDescription isEqualToString:record[@"url"]])
        return NO;
    return _task == task || (_task == nil && _adoptsRelaunchedTask);
}

- (void)URLSession:(NSURLSession *)session
                 downloadTask:(NSURLSessionDownloadTask *)downloadTask
                 didWriteData:(int64_t)bytesWritten
            totalBytesWritten:(int64_t)totalBytesWritten
    totalBytesExpectedToWrite:(int64_t)totalBytesExpectedToWrite {
    NSDictionary *record = [SPKUpdateDownloader record];
    if (![self ownsTask:downloadTask record:record])
        return;
    if (!_task) {
        _task = downloadTask;
        _adoptsRelaunchedTask = NO;
        [self moveToState:SPKUpdateDownloadStateDownloading error:nil];
    }
    self.bytesReceived = totalBytesWritten;
    self.bytesExpected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : [record[@"size"] longLongValue];
    if (CACurrentMediaTime() - _lastProgressPost >= kSPKProgressPostInterval)
        [self postChange];
}

- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)downloadTask didFinishDownloadingToURL:(NSURL *)location {
    NSDictionary *record = [SPKUpdateDownloader record];
    if (![self ownsTask:downloadTask record:record])
        return;
    _task = nil;
    _adoptsRelaunchedTask = NO;
    [NSFileManager.defaultManager removeItemAtURL:[SPKUpdateDownloader resumeDataURL] error:NULL];

    NSHTTPURLResponse *http = [downloadTask.response isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)downloadTask.response : nil;
    if (http.statusCode != 200 && http.statusCode != 206) {
        NSString *reason = [NSString stringWithFormat:@"HTTP %ld", (long)http.statusCode];
        [self moveToState:SPKUpdateDownloadStateFailed error:SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorHTTPStatus, reason, nil)];
        return;
    }
    // The system deletes `location` once this returns, so the file moves now; verifying waits.
    NSURL *final = [SPKUpdateDownloader fileURLForRecord:record];
    NSURL *partial = [final URLByAppendingPathExtension:kSPKPartialExtension];
    NSError *moveError = nil;
    [NSFileManager.defaultManager removeItemAtURL:partial error:NULL];
    if (![SPKUpdateDownloader ensureDirectory] || ![NSFileManager.defaultManager moveItemAtURL:location toURL:partial error:&moveError]) {
        [self moveToState:SPKUpdateDownloadStateFailed error:SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorFileSystem, @"cannot move the download", moveError)];
        return;
    }
    self.bytesReceived = self.bytesExpected;
    [self moveToState:SPKUpdateDownloadStateVerifying error:nil];
    [self verifyFileAtURL:partial finalURL:final record:record];
}

- (void)verifyFileAtURL:(NSURL *)partial finalURL:(NSURL *)final record:(NSDictionary *)record {
    unsigned long long expectedSize = [record[@"size"] unsignedLongLongValue];
    NSString *expectedHash = [record[@"sha256"] lowercaseString];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *error = nil;
        unsigned long long size = [SPKUpdateDownloader sizeOfFileAtURL:partial];
        if (size != expectedSize) {
            error = SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorSizeMismatch, [NSString stringWithFormat:@"%llu bytes, expected %llu", size, expectedSize], nil);
        } else {
            NSError *readError = nil;
            NSData *digest = SPKSHA256OfFile(partial, &readError);
            if (!digest)
                error = SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorFileSystem, @"cannot read the download", readError);
            else if (![SPKHexString(digest) isEqualToString:expectedHash])
                error = SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorHashMismatch, [NSString stringWithFormat:@"sha256 %@", SPKHexString(digest)], nil);
        }
        if (!error) {
            NSError *moveError = nil;
            [NSFileManager.defaultManager removeItemAtURL:final error:NULL];
            if (![NSFileManager.defaultManager moveItemAtURL:partial toURL:final error:&moveError])
                error = SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorFileSystem, @"cannot keep the download", moveError);
        }
        if (error)
            [NSFileManager.defaultManager removeItemAtURL:partial error:NULL];
        dispatch_async(dispatch_get_main_queue(), ^{
            // Discarded or replaced while hashing.
            if (![[SPKUpdateDownloader record][@"url"] isEqualToString:record[@"url"]]) {
                [NSFileManager.defaultManager removeItemAtURL:final error:NULL];
                [self finishBackgroundEvents];
                return;
            }
            if (error) {
                [self moveToState:SPKUpdateDownloadStateFailed error:error];
                [self finishBackgroundEvents];
                return;
            }
            NSMutableDictionary *ready = [record mutableCopy];
            ready[@"ready"] = @YES;
            [SPKUpdateDownloader setRecord:ready];
            SPKLog(@"Update", @"Downloaded and verified %@", record[@"name"]);
            [self moveToState:SPKUpdateDownloadStateReady error:nil];
            [self finishBackgroundEvents];
        });
    });
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (!error)
        return; // success was handled when the file arrived
    NSDictionary *record = [SPKUpdateDownloader record];
    if (![self ownsTask:task record:record])
        return;
    _task = nil;
    _adoptsRelaunchedTask = NO;
    NSData *resumeData = error.userInfo[NSURLSessionDownloadTaskResumeData];
    if ([resumeData isKindOfClass:[NSData class]] && [SPKUpdateDownloader ensureDirectory])
        [resumeData writeToURL:[SPKUpdateDownloader resumeDataURL] atomically:YES];
    BOOL resumable = [NSFileManager.defaultManager fileExistsAtPath:[SPKUpdateDownloader resumeDataURL].path];
    // A pause, or the system cancelling after a force quit: nothing went wrong.
    BOOL cancelled = [error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled;
    NSError *failure = cancelled ? nil : SPKUpdateDownloadMakeError(SPKUpdateDownloadErrorNetwork, error.localizedDescription ?: @"transfer failed", error);
    if (!resumable && cancelled) {
        [self moveToState:SPKUpdateDownloadStateIdle error:nil];
        return;
    }
    [self moveToState:resumable ? SPKUpdateDownloadStatePaused : SPKUpdateDownloadStateFailed error:failure];
}

- (void)URLSessionDidFinishEventsForBackgroundURLSession:(NSURLSession *)session {
    // Calling the handler lets iOS suspend the app again, so it waits for a hash in progress.
    // If iOS ends the app anyway, the next launch verifies the kept file (reattachToTasks).
    if (self.state != SPKUpdateDownloadStateVerifying)
        [self finishBackgroundEvents];
}

- (void)finishBackgroundEvents {
    void (^completion)(void) = _backgroundEventsCompletion;
    _backgroundEventsCompletion = nil;
    if (completion)
        completion();
}

@end
