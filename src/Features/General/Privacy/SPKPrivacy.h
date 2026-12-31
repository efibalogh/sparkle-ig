#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Telemetry categories behind the Data Privacy switches. Raw values match the
/// category argument passed from the generated hook trampolines.
typedef NS_ENUM(NSInteger, SPKPrivacyCategory) {
    SPKPrivacyCategoryTelemetry = 0,
    SPKPrivacyCategoryAnalyticsUploads,
    SPKPrivacyCategoryPerformanceLogs,
    SPKPrivacyCategoryCrashDiagnostics,
    SPKPrivacyCategoryBugReports,
    SPKPrivacyCategoryAttribution,
    SPKPrivacyCategoryQPLCore,
    SPKPrivacyCategoryMetaTelemetry,
    SPKPrivacyCategoryAdRequests,
};

FOUNDATION_EXPORT NSString *const kSPKPrivacyTelemetryKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyAnalyticsUploadsKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyPerformanceLogsKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyCrashDiagnosticsKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyBugReportsKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyAttributionKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyQPLCoreKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyMetaTelemetryKey;
FOUNDATION_EXPORT NSString *const kSPKPrivacyAdRequestsKey;

/// YES while the category's switch is on. Every category defaults to on; an
/// explicitly stored off value stays off, including per-account overrides.
FOUNDATION_EXPORT BOOL SPKPrivacyCategoryEnabled(SPKPrivacyCategory category);

/// C entry points called from the generated assembly trampolines.
FOUNDATION_EXPORT int spk_privacy_telemetry_blocked(int category);
FOUNDATION_EXPORT int spk_privacy_qpl_gate(int index);

/// Re-evaluates the cached QPL gate after the preferences or active account change.
FOUNDATION_EXPORT void SPKPrivacyRefreshQPLGate(void);

/// Installs the privacy blockers once. Reads each switch at call time.
FOUNDATION_EXPORT void SPKInstallPrivacyHooks(void);

NS_ASSUME_NONNULL_END
