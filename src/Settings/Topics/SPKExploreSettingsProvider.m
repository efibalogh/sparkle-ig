#import "SPKExploreSettingsProvider.h"
#import "../SPKNewBadges.h"
#import "SPKStrings.h"

#import "../../Utils.h"
#import "../SPKPreferences.h"
#import "../SPKTopicSettingsSupport.h"

static NSString *const kSPKExploreHideGridKey = @"explore_hide_grid";
static NSString *const kSPKExploreDisableAutoplayKey = @"explore_disable_autoplay";

@implementation SPKExploreSettingsProvider

+ (SPKSetting *)rootSetting {
    SPKSetting *setting = SPKTopicNavigationSetting(SPKL(@"EXPLORE_TITLE"), @"search", 24.0, @[
        SPKTopicSection(SPKL(@"EXPLORE_GRID_HEADER"), @[
            ({
                SPKSetting *s = [SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_HIDE_GRID_TITLE")
                                                           icon:SPKSettingsIcon(@"grid_tall")
                                                    defaultsKey:kSPKExploreHideGridKey];
                s.switchChangeHandler = ^(BOOL isOn) {
                    SPKPreferenceSetObject(@(isOn), kSPKExploreHideGridKey);
                    [[NSNotificationCenter defaultCenter] postNotificationName:SPKHideExploreGridPreferenceDidChangeNotification object:nil];
                };
                s.helpText = SPKL(@"EXPLORE_HIDE_GRID_HELP");
                s;
            }),
            SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_SQUARE_GRID_TITLE")
                                                          icon:SPKSettingsIcon(@"grid_square")
                                                   defaultsKey:@"explore_square_grid"],
                               SPKL(@"EXPLORE_SQUARE_GRID_HELP")),
            ({
                SPKSetting *feed = SPKSettingWithHelp(SPKSettingApplySelectedMenuIcon([SPKSetting menuCellWithTitle:SPKL(@"EXPLORE_DEFAULT_FEED_TITLE")
                                                                                                                 icon:SPKSettingsIcon(@"user_circle")
                                                                                                                 menu:SPKExploreFeedModeMenu()],
                                                                                      SPKSettingsIcon(@"globe")),
                                                      SPKL(@"EXPLORE_DEFAULT_FEED_HELP"));
                feed.defaultsKey = @"explore_feed_mode";
                SPKSettingMarkedNew(feed, @"v1.8.0");
            }),
            ({
                SPKSetting *autoplay = SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_DISABLE_VIDEO_AUTOPLAY_TITLE")
                                                                                     icon:SPKSettingsIcon(@"autoplay_off")
                                                                              defaultsKey:kSPKExploreDisableAutoplayKey],
                                                          SPKL(@"EXPLORE_DISABLE_VIDEO_AUTOPLAY_HELP"));
                // Shows or hides the Carousel Badge row below.
                autoplay.reloadsTableOnSwitchChange = YES;
                SPKSettingMarkedNew(autoplay, @"v1.8.0");
            }),
            ({
                SPKSetting *badge = SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_CAROUSEL_BADGE_TITLE")
                                                                                  icon:SPKSettingsIcon(@"carousel")
                                                                           defaultsKey:@"explore_carousel_badge"],
                                                       SPKL(@"EXPLORE_CAROUSEL_BADGE_HELP"));
                badge.hiddenProvider = ^BOOL {
                    return ![SPKUtils getBoolPref:kSPKExploreDisableAutoplayKey];
                };
                SPKSettingMarkedNew(badge, @"v1.8.0");
            }),
        ],
                        nil),
        SPKTopicSection(SPKL(@"EXPLORE_SEARCH_HEADER"), @[
            SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_HIDE_TRENDING_SEARCHES_TITLE")
                                                          icon:SPKSettingsIcon(@"trending")
                                                   defaultsKey:@"explore_hide_trending_searches"
                                               requiresRestart:YES],
                               SPKL(@"EXPLORE_HIDE_TRENDING_SEARCHES_HELP")),
            SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_HIDE_RECENT_SEARCHES_TITLE")
                                                          icon:SPKSettingsIcon(@"search")
                                                   defaultsKey:@"explore_hide_recent_searches"
                                               requiresRestart:YES],
                               SPKL(@"EXPLORE_HIDE_RECENT_SEARCHES_HELP")),
            SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_PIN_PEOPLE_TITLE")
                                                          icon:SPKSettingsIcon(@"pin")
                                                   defaultsKey:@"explore_search_pins"],
                               SPKL(@"EXPLORE_PIN_PEOPLE_HELP")),
            SPKSettingMarkedNew(SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_RESTORE_ACCOUNT_SEARCH_TITLE")
                                                                              icon:SPKSettingsIcon(@"user_circle")
                                                                       defaultsKey:@"explore_restore_account_search"],
                                                   SPKL(@"EXPLORE_RESTORE_ACCOUNT_SEARCH_HELP")),
                                @"v1.7.0"),
            SPKSettingMarkedNew(SPKSettingWithHelp([SPKSetting switchCellWithTitle:SPKL(@"EXPLORE_HIDE_SUGGESTIONS_TITLE")
                                                                              icon:SPKSettingsIcon(@"search_gen_ai")
                                                                       defaultsKey:@"explore_hide_search_suggestions"],
                                                   SPKL(@"EXPLORE_HIDE_SUGGESTIONS_HELP")),
                                @"v1.8.0"),
        ],
                        nil),
    ]);
    return SPKSettingMarkedNewWithID(setting, @"v1.8.0", @"explore_page");
}

@end
