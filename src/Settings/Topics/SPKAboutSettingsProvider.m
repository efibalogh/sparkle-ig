#import "SPKStrings.h"
#import "SPKAboutSettingsProvider.h"
#import "../../Features/Tools/SPKNotificationSupport.h"

#import "../../AssetUtils.h"
#import "../../Shared/Links/SPKIssueReport.h"
#import "../../Shared/Updates/SPKChangelogViewController.h"
#import "../../Shared/Updates/SPKUpdateDownloadPresenter.h"
#import "../../Shared/Updates/SPKUpdateDownloader.h"
#import "../../Shared/Updates/SPKUpdateFeed.h"
#import "../../Shared/Updates/SPKUpdateSheetViewController.h"
#import "../../Shared/UI/SPKIGAlertPresenter.h"
#import "../../Shared/Updates/SPKUpdateChecker.h"
#import "../../Tweak.h"
#import "../../Utils.h"
#import "../SPKNewBadges.h"
#import "../SPKTopicSettingsSupport.h"
#import "../../Shared/UI/SPKFont.h"

/// The installed version, which doubles as the way to check for a newer one: it shows what the
/// last check found, and a tap opens the update sheet or checks again.
static SPKSetting *SPKSparkleVersionCell(void) {
    SPKSetting *version = [SPKSetting buttonCellWithTitle:SPKL(@"ABOUT_INFORMATION_SPARKLE_TITLE")
                                                 subtitle:SPKVersionString
                                                     icon:SPKSettingsIcon(@"action")
                                                   action:^{
                                                       [SPKUpdateChecker checkNowFromViewController:SPKSettingsTopPresenter()];
                                                   }];
    version.accessoryTextProvider = ^NSString * {
        if ([SPKUpdateChecker isChecking])
            return SPKL(@"ABOUT_UPDATES_CHECKING_VALUE");
        if ([SPKUpdateChecker updateAvailable])
            return SPKL(@"ABOUT_UPDATES_UPDATE_BADGE");
        if ([SPKUpdateChecker lastCheckFailed])
            return SPKL(@"ABOUT_UPDATES_CHECK_FAILED_VALUE");
        return [SPKUpdateChecker latestKnownVersion] ? SPKL(@"ABOUT_UPDATES_UP_TO_DATE_VALUE") : nil;
    };
    version.accessoryTextProminentProvider = ^BOOL {
        return ![SPKUpdateChecker isChecking] && [SPKUpdateChecker updateAvailable];
    };
    return version;
}

/// Styled as a link, but opened in an in-app Safari view: handed to the system, the
/// GitHub app claims the link and drops the prefilled form fields.
static SPKSetting *SPKFeedbackLinkCell(NSString *title, NSString *subtitle, NSString *icon, NSString *url, void (^open)(void)) {
    SPKSetting *row = [SPKSetting linkCellWithTitle:title subtitle:subtitle icon:SPKSettingsIcon(icon) url:url];
    row.action = open;
    return row;
}

#if SPK_DEV
/// Shows what the release feed resolved to, or why it was rejected.
static void SPKUpdatesDevShowFeedResult(SPKUpdateBuild *build, NSError *error) {
    NSString *title = build ? SPKL(@"ABOUT_UPDATES_DEV_FEED_VERIFIED_TITLE") : SPKL(@"ABOUT_UPDATES_DEV_FEED_REJECTED_TITLE");
    NSString *details;
    if (build) {
        NSMutableString *hex = [NSMutableString string];
        const uint8_t *bytes = build.sha256.bytes;
        for (NSUInteger i = 0; i < 8; i++)
            [hex appendFormat:@"%02x", bytes[i]];
        NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)build.size countStyle:NSByteCountFormatterCountStyleFile];
        details = [NSString stringWithFormat:@"%@ · IG %@ · %@\n%@\nsha256 %@…", build.variant, build.instagramVersion, size, build.fileName, hex]; // SPK_I18N_IGNORE: dev diagnostics
    } else {
        details = [NSString stringWithFormat:@"%ld: %@", (long)error.code, error.userInfo[NSDebugDescriptionErrorKey] ?: @""]; // SPK_I18N_IGNORE: dev diagnostics
    }
    [SPKIGAlertPresenter presentAlertFromViewController:topMostController()
                                                  title:title
                                                message:details
                                                actions:@[ [SPKIGAlertAction actionWithTitle:SPKL(@"COMMON_ACTION_CLOSE") style:SPKIGAlertActionStyleCancel handler:nil] ]];
}

/// Fetches and verifies the release feed for the latest known version and shows what it resolved to.
static void SPKUpdatesDevVerifyReleaseFeed(void) {
    [SPKUpdateChecker fetchVerifiedBuildWithCompletion:^(SPKUpdateBuild *build, NSError *error) {
        SPKUpdatesDevShowFeedResult(build, error);
    }];
}

/// Starts, pauses or resumes the update download; the row shows where it stands.
static SPKSetting *SPKUpdatesDevDownloadCell(void) {
    SPKSetting *row = [SPKSetting buttonCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_TITLE")
                                             subtitle:nil
                                                 icon:nil
                                               action:^{
                                                   SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
                                                   if (downloader.state == SPKUpdateDownloadStateDownloading) {
                                                       [downloader pause];
                                                       return;
                                                   }
                                                   [SPKUpdateDownloadPresenter downloadLatestUpdate];
                                               }];
    row.accessoryTextProvider = ^NSString * {
        SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
        switch (downloader.state) {
        case SPKUpdateDownloadStateIdle:
            return nil;
        case SPKUpdateDownloadStateDownloading:
            return [NSNumberFormatter localizedStringFromNumber:@(floor(downloader.progress * 100.0) / 100.0) numberStyle:NSNumberFormatterPercentStyle];
        case SPKUpdateDownloadStatePaused:
            return SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_PAUSED_VALUE");
        case SPKUpdateDownloadStateVerifying:
            return SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_VERIFYING_VALUE");
        case SPKUpdateDownloadStateReady:
            return SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_READY_VALUE");
        case SPKUpdateDownloadStateFailed:
            return SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_FAILED_VALUE");
        }
        return nil;
    };
    // Diagnostics: bytes so far, and why it last stopped.
    row.subtitleProvider = ^NSString * {
        SPKUpdateDownloader *downloader = [SPKUpdateDownloader sharedDownloader];
        if (downloader.state == SPKUpdateDownloadStateIdle)
            return nil;
        NSString *bytes = [NSString stringWithFormat:@"%@ / %@", // SPK_I18N_IGNORE: dev diagnostics
                                                     [NSByteCountFormatter stringFromByteCount:downloader.bytesReceived countStyle:NSByteCountFormatterCountStyleFile],
                                                     [NSByteCountFormatter stringFromByteCount:downloader.bytesExpected countStyle:NSByteCountFormatterCountStyleFile]];
        NSError *error = downloader.lastError;
        if (!error)
            return bytes;
        return [NSString stringWithFormat:@"%@ · %ld %@", bytes, (long)error.code, error.userInfo[NSDebugDescriptionErrorKey] ?: @""]; // SPK_I18N_IGNORE: dev diagnostics
    };
    return row;
}

// Dev builds only: compare against a pretend installed version, or a feed of your own, to see the
// update sheet without publishing a release.
static NSDictionary *SPKUpdatesDevSection(void) {
    return SPKTopicSection(@"", @[
        [SPKSetting textFieldCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_INSTALLED_VERSION_TITLE")
                               placeholder:SPKVersionString
                              keyboardType:UIKeyboardTypeDefault
                               defaultsKey:@"app_update_dev_installed_version"],
        [SPKSetting textFieldCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_FEED_URL_TITLE")
                               placeholder:@"https://…/latest.json or {\"version\":…}" // SPK_I18N_IGNORE: feed example
                              keyboardType:UIKeyboardTypeURL
                               defaultsKey:@"app_update_dev_feed_url"],
        [SPKSetting buttonCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_RESET_STATE_TITLE")
                               subtitle:nil
                                   icon:nil
                                 action:^{
                                     [SPKUpdateChecker resetState];
                                 }],
        [SPKSetting buttonCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_VERIFY_FEED_TITLE")
                               subtitle:nil
                                   icon:nil
                                 action:^{
                                     SPKUpdatesDevVerifyReleaseFeed();
                                 }],
        SPKUpdatesDevDownloadCell(),
        [SPKSetting buttonCellWithTitle:SPKL(@"DEV_UPDATES_INSTALL_CHOOSER_TITLE")
                               subtitle:nil
                                   icon:nil
                                 action:^{
                                     // The order differs by build, so either one can be previewed.
                                     NSMutableArray<SPKIGAlertAction *> *actions = [NSMutableArray array];
                                     for (NSString *variant in @[ @"standard", @"no-ext" ]) { // SPK_I18N_IGNORE: feed variant ids
                                         [actions addObject:[SPKIGAlertAction actionWithTitle:variant
                                                                                        style:SPKIGAlertActionStyleDefault
                                                                                      handler:^{
                                                                                          // After the action sheet has gone, or the chooser finds it still presenting.
                                                                                          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                                                                                              [SPKUpdateSheetViewController presentInstallPageFromViewController:nil variant:variant];
                                                                                          });
                                                                                      }]];
                                     }
                                     [actions addObject:[SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_CANCEL") style:SPKIGAlertActionStyleCancel handler:nil]];
                                     [SPKIGAlertPresenter presentActionSheetFromViewController:nil
                                                                                         title:[SPKUpdateFeed currentInstallVariant]
                                                                                       message:nil
                                                                                       actions:actions];
                                 }],
        [SPKSetting buttonCellWithTitle:SPKL(@"ABOUT_UPDATES_DEV_DOWNLOAD_DELETE_TITLE")
                               subtitle:nil
                                   icon:nil
                                 action:^{
                                     [[SPKUpdateDownloader sharedDownloader] discard];
                                 }]
    ],
                           nil);
}
#endif

@implementation SPKAboutSettingsProvider

+ (SPKSetting *)rootSetting {
    // Larger, bolder title so it reads in balance with the 45pt Ko-fi icon.
    SPKSetting *donate = [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_GENERAL_DONATE_WAFFLE_TITLE")
                                              subtitle:@""
                                              imageUrl:@"https://cdn.prod.website-files.com/5c14e387dab576fe667689cf/670f5a01229bf8a18f97a3c1_favion.png"
                                                   url:@"https://ko-fi.com/sparkle_ig"];
    donate.userInfo = @{
        @"titleFont" : [SPKFont fontForStyle:SPKFontStyleTitle3 weight:UIFontWeightSemibold],
        @"remoteImageCircular" : @NO
    };

    NSMutableArray *sections = [@[
        SPKTopicSection(SPKL(@"ABOUT_SUPPORT_HEADER"), @[
            SPKSettingWithHelp(donate, SPKL(@"ABOUT_SUPPORT_DONATE_HELP"))
        ],
                        nil),
        SPKTopicSection(SPKL(@"ABOUT_INFORMATION_HEADER"), @[
            SPKSparkleVersionCell(),
            [SPKSetting staticCellWithTitle:SPKL(@"ABOUT_INFORMATION_INSTAGRAM_TITLE")
                                   subtitle:[SPKUtils IGVersionString]
                                       icon:SPKSettingsIcon(@"app")],
            [SPKSetting staticCellWithTitle:SPKL(@"ABOUT_INFORMATION_BUNDLE_ID_TITLE")
                                   subtitle:[SPKNotificationSupport installBundleIdentifier]
                                       icon:SPKSettingsIcon(@"key")]
        ],
                        nil),
        SPKTopicSection(@"", @[
            [SPKSetting navigationCellWithTitle:SPKL(@"ABOUT_INFORMATION_CHANGELOG_TITLE")
                                       subtitle:@""
                                           icon:SPKSettingsIcon(@"history")
                                 viewController:[SPKChangelogViewController new]],
        ],
                        nil),
        SPKTopicSection(SPKL(@"ABOUT_FEEDBACK_HEADER"), @[
            SPKSettingMarkedNewWithID(SPKFeedbackLinkCell(SPKL(@"ABOUT_FEEDBACK_REPORT_BUG_TITLE"),
                                                          SPKL(@"ABOUT_FEEDBACK_REPORT_BUG_SUBTITLE"),
                                                          @"flag", SPKIssueReportBugURLString(),
                                                          ^{
                                                              SPKIssueReportOpenBugForm();
                                                          }),
                                      @"v1.7.0", @"about_feedback_report_bug"),
            SPKSettingMarkedNewWithID(SPKFeedbackLinkCell(SPKL(@"ABOUT_FEEDBACK_REQUEST_FEATURE_TITLE"),
                                                          SPKL(@"ABOUT_FEEDBACK_REQUEST_FEATURE_SUBTITLE"),
                                                          @"comment", SPKIssueReportFeatureURLString(),
                                                          ^{
                                                              SPKIssueReportOpenFeatureForm();
                                                          }),
                                      @"v1.7.0", @"about_feedback_request_feature")
        ],
                        SPKL(@"ABOUT_FEEDBACK_FOOTER")),
        SPKTopicSection(@"", @[
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_INFORMATION_WAFFLE_TITLE")
                                 subtitle:SPKL(@"ABOUT_INFORMATION_SPARKLE_DEVELOPER_SUBTITLE")
                                 imageUrl:@"https://avatars.githubusercontent.com/u/117626247?v=4"
                                      url:@"https://github.com/efibalogh"],
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_INFORMATION_VIEW_SOURCE_CODE_TITLE")
                                 subtitle:SPKL(@"ABOUT_INFORMATION_TAP_OPEN_GITHUB_SUBTITLE")
                                 imageUrl:@"https://i.imgur.com/BBUNzeP.png"
                                      url:@"https://github.com/efibalogh/sparkle-ig"]
        ],
                        nil),
        SPKTopicSection(SPKL(@"ABOUT_COMMUNITY_HEADER"), @[
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_COMMUNITY_TELEGRAM_CHANNEL_TITLE")
                                 subtitle:SPKL(@"ABOUT_COMMUNITY_JOIN_COMMUNITY_UPDATES_SUPPORT_SUBTITLE")
                                 imageUrl:@"https://upload.wikimedia.org/wikipedia/commons/thumb/8/82/Telegram_logo.svg/960px-Telegram_logo.svg.png"
                                      url:@"https://t.me/sparkle_ig"],
        ],
                        nil),
        SPKTopicSection(SPKL(@"ABOUT_CREDITS_HEADER"), @[
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_CREDITS_SOCUUL_SCINSTA_TITLE")
                                 subtitle:SPKL(@"ABOUT_CREDITS_BASE_PROJECT_SPARKLE_BUILT_SUBTITLE")
                                 imageUrl:@"https://i.imgur.com/c9CbytZ.png"
                                      url:@"https://github.com/SoCuul/SCInsta"],
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_CREDITS_RYUK_RYUKGRAM_TITLE")
                                 subtitle:SPKL(@"ABOUT_CREDITS_CODE_INSPIRATION_HELP_SUBTITLE")
                                 imageUrl:@"https://avatars.githubusercontent.com/u/51106560?v=4"
                                      url:@"https://github.com/faroukbmiled/"],
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_CREDITS_N3D1117_INSTASANE_TITLE")
                                 subtitle:SPKL(@"ABOUT_CREDITS_FOLLOWING_FEED_MODE_SUBTITLE")
                                 imageUrl:@"https://avatars.githubusercontent.com/u/11541888?v=4"
                                      url:@"https://github.com/n3d1117/InstaSane"],
            [SPKSetting linkCellWithTitle:SPKL(@"ABOUT_CREDITS_ASDFZXCVBN_ZXPLUGINSINJECT_TITLE")
                                 subtitle:SPKL(@"ABOUT_CREDITS_FIXES_SIDELOADED_INSTALLS_SUBTITLE")
                                 imageUrl:@"https://avatars.githubusercontent.com/u/109937991?v=4"
                                      url:@"https://github.com/asdfzxcvbn/zxPluginsInject"]
        ],
                        nil),
        SPKTopicSection(@"", @[
            [SPKSetting staticCellWithTitle:@"@grxphxnx" // SPK_I18N_IGNORE: contributor name
                                   subtitle:SPKL(@"ABOUT_CREDITS_LOCALIZATION_SUBTITLE")
                                   imageUrl:@"https://avatars.githubusercontent.com/u/26267688?v=4"]
        ],
                        nil)
    ] mutableCopy];
#if SPK_DEV
    // Right under Information, beside the version row it drives.
    [sections insertObject:SPKUpdatesDevSection() atIndex:2];
#endif
    return SPKTopicNavigationSetting(SPKL(@"ABOUT_TITLE"), @"info", 24.0, sections);
}

@end
