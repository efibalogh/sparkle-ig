#import "SPKPrivacySettingsProvider.h"

#import "SPKStrings.h"
#import "../SPKTopicSettingsSupport.h"
#import "../../Features/General/Privacy/SPKPrivacy.h"

@implementation SPKPrivacySettingsProvider

+ (SPKSetting *)rootSetting {
    NSArray *rows = @[
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_TELEMETRY_TITLE")
                                                     icon:SPKSettingsIcon(@"activity")
                                              defaultsKey:kSPKPrivacyTelemetryKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_TELEMETRY_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_ANALYTICS_UPLOADS_TITLE")
                                                     icon:SPKSettingsIcon(@"cloud")
                                              defaultsKey:kSPKPrivacyAnalyticsUploadsKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_ANALYTICS_UPLOADS_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_PERFORMANCE_LOGS_TITLE")
                                                     icon:SPKSettingsIcon(@"sliders")
                                              defaultsKey:kSPKPrivacyPerformanceLogsKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_PERFORMANCE_LOGS_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_QPL_TITLE")
                                                     icon:SPKSettingsIcon(@"beaker")
                                              defaultsKey:kSPKPrivacyQPLCoreKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_QPL_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_CRASH_DIAGNOSTICS_TITLE")
                                                     icon:SPKSettingsIcon(@"warning")
                                              defaultsKey:kSPKPrivacyCrashDiagnosticsKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_CRASH_DIAGNOSTICS_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_BUG_REPORTS_TITLE")
                                                     icon:SPKSettingsIcon(@"flag")
                                              defaultsKey:kSPKPrivacyBugReportsKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_BUG_REPORTS_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_ATTRIBUTION_TITLE")
                                                     icon:SPKSettingsIcon(@"ads")
                                              defaultsKey:kSPKPrivacyAttributionKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_ATTRIBUTION_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_META_TELEMETRY_TITLE")
                                                     icon:SPKSettingsIcon(@"eye_off")
                                              defaultsKey:kSPKPrivacyMetaTelemetryKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_META_TELEMETRY_HELP")),
        SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"DATA_PRIVACY_BLOCK_AD_REQUESTS_TITLE")
                                                     icon:SPKSettingsIcon(@"circle_off")
                                              defaultsKey:kSPKPrivacyAdRequestsKey],
                           SPKL(@"DATA_PRIVACY_BLOCK_AD_REQUESTS_HELP")),
    ];
    NSArray *sections = @[
        SPKTopicSection(SPKL(@"DATA_PRIVACY_TITLE"), rows, SPKL(@"DATA_PRIVACY_FOOTER"))
    ];
    return SPKTopicNavigationSetting(SPKL(@"DATA_PRIVACY_TITLE"), @"lock", 24.0, sections);
}

@end
