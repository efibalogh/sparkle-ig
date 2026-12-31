#import "SPKReelsScrollLockManager.h"

#import <Security/Security.h>
#import <UIKit/UIKit.h>
#import <stdatomic.h>
#import <time.h>

#import "../../App/SPKStabilityGuard.h"
#import "../../Settings/SPKSettingsViewController.h"
#import "../../Utils.h"
#import "SPKStrings.h"

FOUNDATION_EXPORT void SPKInstallDisableScrollingReelsHooksIfEnabled(void);

static NSString *const kSPKLockPrefKey = @"reels_disable_scrolling";
static NSString *const kSPKLockRecordService = @"com.sparkle.sparkle.commitmentlock.reels_disable_scrolling";
static NSTimeInterval const kSPKLockTurnOffDelay = 24.0 * 60.0 * 60.0;
static NSInteger const kSPKLockMaxCrashedAttempts = 2;

// Record fields. The first group describes how strict the lock is and is what an
// undo restores; elapsed time always keeps counting.
static NSString *const kPermanent = @"permanent";
static NSString *const kDuration = @"duration"; // lock end, on the elapsed scale
static NSString *const kNeedsPasscode = @"needsPasscode";
static NSString *const kDelayedOff = @"delayedOff";
static NSString *const kOffRequestedAt = @"offRequestedAt"; // on the elapsed scale

static NSString *const kVersion = @"version";
static NSString *const kPrefKey = @"prefKey";
static NSString *const kElapsed = @"elapsed";
static NSString *const kLastClock = @"lastClock";
static NSString *const kPending = @"pending";
static NSString *const kPrevious = @"previous"; // absent while pending: there was no lock
static NSString *const kInstallCreated = @"installCreated";
static NSString *const kPasscodeFailures = @"passcodeFailures";
static NSString *const kPasscodeRetryAt = @"passcodeRetryAt"; // on the elapsed scale
static NSString *const kAttemptRunning = @"attemptRunning";
static NSString *const kCrashedAttempts = @"crashedAttempts";

// Mirrors "a lock record exists" for the hooks, which run during layout.
static atomic_bool sSPKLockActive = false;

static NSArray<NSString *> *SPKLockConditionKeys(void) {
    return @[ kPermanent, kDuration, kNeedsPasscode, kDelayedOff, kOffRequestedAt ];
}

static NSTimeInterval SPKLockClock(void) {
    return (NSTimeInterval)clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / (NSTimeInterval)NSEC_PER_SEC;
}

BOOL SPKReelsScrollingDisabled(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [SPKReelsScrollLockManager sharedManager];
    });
    return atomic_load(&sSPKLockActive) || [SPKUtils getBoolPref:kSPKLockPrefKey];
}

@interface SPKReelsScrollLockManager ()
@property (nonatomic, strong, nullable) NSDictionary *record;
/// The keychain could not be read, which says nothing about whether a lock exists.
@property (nonatomic) BOOL recordUnreadable;
@end

@implementation SPKReelsScrollLockManager

+ (instancetype)sharedManager {
    static SPKReelsScrollLockManager *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SPKReelsScrollLockManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    if ((self = [super init])) {
        [self loadRecord];
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserver:self selector:@selector(appDidBecomeActive) name:UIApplicationDidBecomeActiveNotification object:nil];
        [center addObserver:self selector:@selector(appWillResignActive) name:UIApplicationWillResignActiveNotification object:nil];
        [center addObserver:self selector:@selector(launchDidStabilize) name:SPKStabilityGuardLaunchDidStabilizeNotification object:nil];
        [center addObserver:self selector:@selector(settingsVisitBoundary:) name:SPKSettingsPageVisitBoundaryNotification object:nil];
    }
    return self;
}

#pragma mark - Keychain record

- (NSDictionary *)recordQuery {
    return @{
        (__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService : kSPKLockRecordService,
    };
}

- (nullable NSDictionary *)readRecordWithStatus:(OSStatus *)statusOut {
    NSMutableDictionary *query = [[self recordQuery] mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (statusOut)
        *statusOut = status;
    if (status != errSecSuccess || !result)
        return nil;
    NSData *data = (__bridge_transfer NSData *)result;
    id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [parsed isKindOfClass:[NSDictionary class]] ? parsed : nil;
}

// Updated in place: deleting first would drop the lock if the add then failed.
- (BOOL)saveRecord:(NSDictionary *)record {
    NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:nil];
    if (!data)
        return NO;
    NSDictionary *attributes = @{
        (__bridge id)kSecValueData : data,
        // Readable on a background launch, unlike the passcode item.
        (__bridge id)kSecAttrAccessible : (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    };
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)[self recordQuery], (__bridge CFDictionaryRef)attributes);
    if (status == errSecItemNotFound) {
        NSMutableDictionary *item = [[self recordQuery] mutableCopy];
        [item addEntriesFromDictionary:attributes];
        status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
    }
    if (status != errSecSuccess) {
        SPKWarnLog(@"ReelsLock", @"Could not save the lock record: %d", (int)status);
        return NO;
    }
    [self adoptRecord:record];
    return YES;
}

- (void)adoptRecord:(nullable NSDictionary *)record {
    self.record = record;
    atomic_store(&sSPKLockActive, record != nil);
}

- (BOOL)deleteRecord {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)[self recordQuery]);
    if (status != errSecSuccess && status != errSecItemNotFound) {
        SPKWarnLog(@"ReelsLock", @"Could not delete the lock record: %d", (int)status);
        return NO;
    }
    [self removePasscode];
    [NSFileManager.defaultManager removeItemAtPath:[self installMarkerPath] error:nil];
    [self adoptRecord:nil];
    return YES;
}

- (void)loadRecord {
    OSStatus status = errSecSuccess;
    NSDictionary *record = [self readRecordWithStatus:&status];
    self.recordUnreadable = !record && status != errSecItemNotFound;
    if (!record) {
        if (self.recordUnreadable)
            SPKWarnLog(@"ReelsLock", @"Lock record unreadable: %d", (int)status);
        return;
    }
    if ([self recordBelongsToRemovedInstall:record]) {
        SPKLog(@"ReelsLock", @"Clearing a lock left behind by a removed install");
        [self deleteRecord];
        return;
    }
    [self writeInstallMarker];
    [self adoptRecord:record];
    // Only one process shows the page the changes were made on, so it was left.
    [self checkpointCommitting:YES];
    [self finishIfDue];
    [self repairPreference];
}

#pragma mark - Install identity

// Keychain items outlive the app, and a permanent lock is meant to end with a
// reinstall. A missing marker alone proves nothing (a file manager can delete it),
// so the data container also has to be a different one.
- (NSString *)installMarkerPath {
    NSString *support = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    return [[support stringByAppendingPathComponent:@"com.sparkle.sparkle"] stringByAppendingPathComponent:@"reels-lock-install"];
}

- (NSTimeInterval)installCreated {
    NSString *library = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES).firstObject;
    NSDate *created = [NSFileManager.defaultManager attributesOfItemAtPath:library error:nil][NSFileCreationDate];
    return created.timeIntervalSince1970;
}

- (BOOL)recordBelongsToRemovedInstall:(NSDictionary *)record {
    if ([NSFileManager.defaultManager fileExistsAtPath:[self installMarkerPath]])
        return NO;
    NSTimeInterval recorded = [record[kInstallCreated] doubleValue];
    NSTimeInterval current = [self installCreated];
    return recorded > 0.0 && current > 0.0 && fabs(recorded - current) > 1.0;
}

- (void)writeInstallMarker {
    NSString *path = [self installMarkerPath];
    if ([NSFileManager.defaultManager fileExistsAtPath:path])
        return;
    [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                            withIntermediateDirectories:YES
                                             attributes:nil
                                                  error:nil];
    [NSData.data writeToFile:path atomically:YES];
}

#pragma mark - Time

- (NSTimeInterval)elapsedInRecord:(NSDictionary *)record now:(NSTimeInterval)now {
    NSTimeInterval last = [record[kLastClock] doubleValue];
    // Lower than last time means the device rebooted: only the time since then is known.
    NSTimeInterval passed = now >= last ? now - last : now;
    return [record[kElapsed] doubleValue] + passed;
}

- (NSTimeInterval)elapsed {
    return self.record ? [self elapsedInRecord:self.record now:SPKLockClock()] : 0.0;
}

- (NSMutableDictionary *)checkpointedRecord {
    NSTimeInterval now = SPKLockClock();
    NSMutableDictionary *record = [self.record mutableCopy];
    record[kElapsed] = @([self elapsedInRecord:self.record now:now]);
    record[kLastClock] = @(now);
    return record;
}

- (void)checkpointCommitting:(BOOL)commit {
    if (!self.record)
        return;
    NSMutableDictionary *record = [self checkpointedRecord];
    if (commit)
        [record removeObjectsForKeys:@[ kPending, kPrevious ]];
    [self saveRecord:record];
}

/// Ends the lock when its last condition has run out.
- (void)finishIfDue {
    if (!self.record || self.isPermanent)
        return;
    if (self.isTurningOff) {
        if ([self elapsed] - [self.record[kOffRequestedAt] doubleValue] >= kSPKLockTurnOffDelay)
            [self endLockLeavingSettingOn:NO];
        return;
    }
    if (!self.needsPasscode && !self.delaysTurnOff && self.timeRemaining <= 0.0)
        [self endLockLeavingSettingOn:YES];
}

- (BOOL)endLockLeavingSettingOn:(BOOL)on {
    if (![self deleteRecord])
        return NO;
    SPKPreferenceSetObject(@(on), kSPKLockPrefKey);
    [NSUserDefaults.standardUserDefaults synchronize];
    SPKLog(@"ReelsLock", @"Lock ended, setting left %@", on ? @"on" : @"off");
    return YES;
}

/// The lock decides, but the stored value should agree with it once it ends.
- (void)repairPreference {
    if (self.record && ![SPKPreferenceObjectForKey(kSPKLockPrefKey) boolValue])
        SPKPreferenceSetObject(@YES, kSPKLockPrefKey);
}

#pragma mark - State

- (BOOL)isLocked {
    [self finishIfDue];
    return self.record != nil;
}

- (BOOL)isPermanent {
    return [self.record[kPermanent] boolValue];
}

- (BOOL)needsPasscode {
    return [self.record[kNeedsPasscode] boolValue];
}

- (BOOL)delaysTurnOff {
    return [self.record[kDelayedOff] boolValue];
}

- (NSTimeInterval)timeRemaining {
    return MAX(0.0, [self.record[kDuration] doubleValue] - [self elapsed]);
}

- (BOOL)hadTimer {
    return [self.record[kDuration] doubleValue] > 0.0;
}

- (BOOL)isTurningOff {
    return self.record[kOffRequestedAt] != nil;
}

- (NSTimeInterval)turnOffRemaining {
    if (!self.isTurningOff)
        return 0.0;
    return MAX(0.0, kSPKLockTurnOffDelay - ([self elapsed] - [self.record[kOffRequestedAt] doubleValue]));
}

- (CGFloat)waitProgress {
    if (self.isTurningOff)
        return self.turnOffRemaining / kSPKLockTurnOffDelay;
    return self.hadTimer ? self.timeRemaining / [self.record[kDuration] doubleValue] : 0.0;
}

- (BOOL)hasPendingChanges {
    return [self.record[kPending] boolValue];
}

- (BOOL)isCommitted {
    return self.isLocked && (!self.hasPendingChanges || self.record[kPrevious]);
}

- (BOOL)canTurnOff {
    return self.isLocked && !self.isPermanent && !self.isTurningOff && self.timeRemaining <= 0.0;
}

- (NSString *)statusText {
    if (!self.isLocked)
        return nil;
    if (self.isPermanent)
        return SPKL(@"REELS_SCROLL_LOCK_PERMANENT_TITLE");
    if (self.isTurningOff)
        return [NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_STATUS_TURNING_OFF_FORMAT"), [self.class textForInterval:self.turnOffRemaining]];
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    if (self.timeRemaining > 0.0)
        [parts addObject:[NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_STATUS_TIME_LEFT_FORMAT"), [self.class textForInterval:self.timeRemaining]]];
    if (self.needsPasscode)
        [parts addObject:SPKL(@"REELS_SCROLL_LOCK_PASSCODE_TITLE")];
    if (self.delaysTurnOff)
        [parts addObject:SPKL(@"REELS_SCROLL_LOCK_DELAYED_OFF_TITLE")];
    return [parts componentsJoinedByString:@", "];
}

+ (NSString *)textForInterval:(NSTimeInterval)interval {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.locale = [NSLocale localeWithLocaleIdentifier:[SPKStrings activeLanguage]];
    NSDateComponentsFormatter *formatter = [NSDateComponentsFormatter new];
    formatter.calendar = calendar;
    formatter.unitsStyle = NSDateComponentsFormatterUnitsStyleAbbreviated;
    formatter.allowedUnits = NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute;
    formatter.maximumUnitCount = 2;
    // Rounded up to a minute so a running countdown never reads as zero.
    return [formatter stringFromTimeInterval:MAX(60.0, ceil(interval / 60.0) * 60.0)] ?: @"";
}

#pragma mark - Changes

/// Applies a stricter condition, remembering what to go back to if it is undone.
- (BOOL)tightenWithBlock:(void (^)(NSMutableDictionary *record, NSTimeInterval elapsed))block {
    NSMutableDictionary *record;
    if (self.isLocked) {
        record = [self checkpointedRecord];
        if (!self.hasPendingChanges) {
            NSMutableDictionary *previous = [NSMutableDictionary dictionary];
            for (NSString *key in SPKLockConditionKeys())
                previous[key] = record[key];
            record[kPrevious] = previous;
        }
    } else {
        record = [@{
            kVersion : @1,
            kPrefKey : kSPKLockPrefKey,
            kElapsed : @0,
            kLastClock : @(SPKLockClock()),
            kInstallCreated : @([self installCreated]),
        } mutableCopy];
    }
    record[kPending] = @YES;
    // A lock that just got stricter is not on its way out.
    [record removeObjectForKey:kOffRequestedAt];
    block(record, [record[kElapsed] doubleValue]);
    NSDictionary *before = self.record;
    if (![self saveRecord:record])
        return NO;

    // A sideload can accept a write it cannot read back.
    if (![self readRecordWithStatus:NULL]) {
        SPKWarnLog(@"ReelsLock", @"The lock record did not read back");
        // Without a delete, an unreadable first lock could resurface on a later launch.
        if (!before)
            [self deleteRecord];
        [self adoptRecord:before];
        return NO;
    }
    [self writeInstallMarker];
    [self repairPreference];
    return YES;
}

- (BOOL)lockForDuration:(NSTimeInterval)duration {
    if (duration <= self.timeRemaining)
        return NO;
    return [self tightenWithBlock:^(NSMutableDictionary *record, NSTimeInterval elapsed) {
        record[kDuration] = @(elapsed + duration);
    }];
}

- (BOOL)lockPermanently {
    return [self tightenWithBlock:^(NSMutableDictionary *record, __unused NSTimeInterval elapsed) {
        record[kPermanent] = @YES;
    }];
}

- (BOOL)requirePasscode {
    if (![self hasPasscode])
        return NO;
    BOOL saved = [self tightenWithBlock:^(NSMutableDictionary *record, __unused NSTimeInterval elapsed) {
        record[kNeedsPasscode] = @YES;
        [record removeObjectsForKeys:@[ kPasscodeFailures, kPasscodeRetryAt ]];
    }];
    if (!saved)
        [self removePasscode];
    return saved;
}

- (BOOL)delayTurningOff {
    return [self tightenWithBlock:^(NSMutableDictionary *record, __unused NSTimeInterval elapsed) {
        record[kDelayedOff] = @YES;
    }];
}

- (BOOL)undoPendingChanges {
    if (!self.hasPendingChanges)
        return NO;
    NSDictionary *previous = self.record[kPrevious];
    if (!previous)
        return [self deleteRecord];

    NSMutableDictionary *record = [self checkpointedRecord];
    [record removeObjectsForKeys:SPKLockConditionKeys()];
    [record addEntriesFromDictionary:previous];
    [record removeObjectsForKeys:@[ kPending, kPrevious ]];
    if (![self saveRecord:record])
        return NO;
    if (!self.needsPasscode)
        [self removePasscode];
    return YES;
}

- (BOOL)turnOff {
    if (!self.canTurnOff)
        return NO;
    if (!self.delaysTurnOff)
        return [self endLockLeavingSettingOn:NO];
    NSMutableDictionary *record = [self checkpointedRecord];
    record[kOffRequestedAt] = record[kElapsed];
    return [self saveRecord:record];
}

- (BOOL)cancelTurnOff {
    if (!self.isLocked || !self.isTurningOff)
        return NO;
    NSMutableDictionary *record = [self checkpointedRecord];
    [record removeObjectForKey:kOffRequestedAt];
    return [self saveRecord:record];
}

#if SPK_DEV
- (BOOL)devClearLock {
    if (![self deleteRecord])
        return NO;
    self.recordUnreadable = NO;
    return YES;
}
#endif

#pragma mark - Lifecycle

- (void)appDidBecomeActive {
    if (self.recordUnreadable) {
        [self loadRecord];
        if (self.record)
            SPKInstallDisableScrollingReelsHooksIfEnabled();
        return;
    }
    [self checkpointCommitting:NO];
    [self finishIfDue];
}

- (void)appWillResignActive {
    [self prepareForDeliberateExit];
}

- (void)prepareForDeliberateExit {
    if (!self.record)
        return;
    NSMutableDictionary *record = [self checkpointedRecord];
    // A launch crash never gets far enough to resign active.
    [record removeObjectForKey:kAttemptRunning];
    [self saveRecord:record];
}

- (void)launchDidStabilize {
    if (!self.record[kAttemptRunning] && !self.record[kCrashedAttempts])
        return;
    NSMutableDictionary *record = [self.record mutableCopy];
    [record removeObjectsForKeys:@[ kAttemptRunning, kCrashedAttempts ]];
    [self saveRecord:record];
}

- (BOOL)beginSuppressedLaunchAttempt {
    if (!self.record)
        return NO;
    NSMutableDictionary *record = [self.record mutableCopy];
    NSInteger crashed = [record[kCrashedAttempts] integerValue] + ([record[kAttemptRunning] boolValue] ? 1 : 0);
    BOOL skip = crashed >= kSPKLockMaxCrashedAttempts;
    record[kAttemptRunning] = @(!skip);
    record[kCrashedAttempts] = @(skip ? 0 : crashed);
    [self saveRecord:record];
    if (skip)
        SPKWarnLog(@"ReelsLock", @"Leaving the locked hooks out of this launch after repeated crashes");
    return !skip;
}

/// A page listing the setting was opened or left, which ends the visit in which
/// earlier changes could still be undone.
- (void)settingsVisitBoundary:(NSNotification *)notification {
    if (!self.hasPendingChanges)
        return;
    SPKSettingsViewController *page = notification.object;
    BOOL listsSetting = page.searchesAllSettings;
    for (NSDictionary *section in page.sections) {
        for (SPKSetting *row in section[@"rows"]) {
            if ([row isKindOfClass:[SPKSetting class]] && [row.defaultsKey isEqualToString:kSPKLockPrefKey])
                listsSetting = YES;
        }
    }
    if (listsSetting)
        [self checkpointCommitting:YES];
}

#pragma mark - Passcode

- (NSString *)keychainService {
    return @"com.sparkle.sparkle.reelslock.passcode";
}

- (NSString *)lockEnabledDefaultsKey {
    return @"";
}

- (NSString *)protectedContentName {
    return SPKL(@"REELS_LIMITS_DISABLE_SCROLLING_REELS_TITLE");
}

// The base class also wants a flag in NSUserDefaults, which can be edited away.
- (BOOL)isLockEnabled {
    return self.needsPasscode;
}

- (void)setIsLockEnabled:(__unused BOOL)enabled {
}

// The passcode belongs to someone else, so the owner's face must not stand in for it.
- (BOOL)isBiometricsAvailable {
    return NO;
}

- (void)authenticateWithBiometricsWithCompletion:(void (^)(BOOL, NSError *))completion {
    if (completion)
        completion(NO, nil);
}

- (NSTimeInterval)passcodeRetryDelay {
    return MAX(0.0, [self.record[kPasscodeRetryAt] doubleValue] - [self elapsed]);
}

- (BOOL)verifyPasscode:(NSString *)passcode {
    if (!self.record || self.passcodeRetryDelay > 0.0)
        return NO;

    // Counted before checking, so killing the app mid-check does not win a free try.
    NSMutableDictionary *record = [self checkpointedRecord];
    NSInteger failures = [record[kPasscodeFailures] integerValue] + 1;
    NSTimeInterval delay = failures < 5 ? 0.0 : failures == 5 ? 60.0 : failures == 6 ? 300.0 : failures == 7 ? 900.0 : 3600.0;
    record[kPasscodeFailures] = @(failures);
    record[kPasscodeRetryAt] = @([record[kElapsed] doubleValue] + delay);
    if (![self saveRecord:record])
        return NO;

    if (![super verifyPasscode:passcode])
        return NO;
    [record removeObjectsForKeys:@[ kPasscodeFailures, kPasscodeRetryAt ]];
    [self saveRecord:record];
    return YES;
}

@end
