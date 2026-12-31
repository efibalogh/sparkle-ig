#import "SPKStrings.h"
#import "SPKWhatsNewViewController.h"
#import "../Tweak.h"

@implementation SPKWhatsNewViewController

// Release notes are curated from the conventional-commit log for the release range
// (see whats-new.sh). Feature rows carry a per-surface IG catalog glyph; fix rows
// share the `subtract` bullet so they read as one clean list. Icon names are
// SPKAssetUtils override keys — never SF Symbols. Keep in sync with README/FEATURES.
//
// Every content row is replaced wholesale each release. The keys name the change
// rather than its English wording, and the previous release's keys are deleted from
// every catalog, so a stale translation can never be reused for a different row.

// A patch release that extends the previous release's sheet names both versions.
// Set to nil when a release gets a sheet of its own.
static NSString *const SPKWhatsNewPreviousVersion = nil;

- (NSArray<SPKPagedSheetPage *> *)buildPages {
    NSString *intro = SPKWhatsNewPreviousVersion.length
        ? [NSString stringWithFormat:SPKL(@"SETTINGS_WHATS_NEW_TWO_VERSIONS_VALUE_FORMAT"), SPKWhatsNewPreviousVersion, SPKVersionString]
        : [NSString stringWithFormat:SPKL(@"SETTINGS_WHATS_NEW_WHAT_S_NEW_VALUE_FORMAT"), SPKVersionString];
    return @[
        [SPKPagedSheetPage pageWithTitle:SPKL(@"SETTINGS_WHATS_NEW_NEW_FEATURES_TEXT")
                                    body:intro
                                    rows:@[
                                        @{ @"icon": @"story_preview", @"text": SPKL(@"SETTINGS_WHATS_NEW_CHAT_PREVIEW_REBUILT_TEXT") },
                                        @{ @"icon": @"search", @"text": SPKL(@"SETTINGS_WHATS_NEW_EXPLORE_TAB_SEARCH_TEXT") },
                                        @{ @"icon": @"globe", @"text": SPKL(@"SETTINGS_WHATS_NEW_EXPLORE_DEFAULT_FEED_TEXT") },
                                        @{ @"icon": @"settings", @"text": SPKL(@"SETTINGS_WHATS_NEW_EXPLORE_SETTINGS_PAGE_TEXT") },
                                        @{ @"icon": @"lock", @"text": SPKL(@"SETTINGS_WHATS_NEW_REELS_COMMITMENT_LOCK_TEXT") },
                                        @{ @"icon": @"longform", @"text": SPKL(@"SETTINGS_WHATS_NEW_LONG_VIDEO_VIEWER_TEXT") },
                                        @{ @"icon": @"download", @"text": SPKL(@"SETTINGS_WHATS_NEW_IN_APP_UPDATES_TEXT") },
                                        @{ @"icon": @"history", @"text": SPKL(@"SETTINGS_WHATS_NEW_JUST_WATCHED_REEL_TEXT") },
                                    ]],
        [SPKPagedSheetPage pageWithTitle:SPKL(@"SETTINGS_WHATS_NEW_MORE_EXPLORE_TEXT")
                                    body:@""
                                    rows:@[
                                        @{ @"icon": @"expand", @"text": SPKL(@"SETTINGS_WHATS_NEW_RESUME_EXPANDED_VIDEOS_TEXT") },
                                        @{ @"icon": @"messages", @"text": SPKL(@"SETTINGS_WHATS_NEW_CHAT_PREVIEW_OPEN_POSITION_TEXT") },
                                        @{ @"icon": @"autoplay_off", @"text": SPKL(@"SETTINGS_WHATS_NEW_EXPLORE_AUTOPLAY_TEXT") },
                                        @{ @"icon": @"arrow_cw", @"text": SPKL(@"SETTINGS_WHATS_NEW_EXPLORE_CONFIRM_REFRESH_TEXT") },
                                        @{ @"icon": @"search_gen_ai", @"text": SPKL(@"SETTINGS_WHATS_NEW_HIDE_SEARCH_SUGGESTIONS_TEXT") },
                                        @{ @"icon": @"users", @"text": SPKL(@"SETTINGS_WHATS_NEW_REELS_SOCIAL_CONTEXT_TEXT") },
                                        @{ @"icon": @"music", @"text": SPKL(@"SETTINGS_WHATS_NEW_NOTES_PAUSE_AUDIO_TEXT") },
                                        @{ @"icon": @"notification", @"text": SPKL(@"SETTINGS_WHATS_NEW_ACTIVITY_NOTIFICATION_TAP_TEXT") },
                                        @{ @"icon": @"profile_analyzer", @"text": SPKL(@"SETTINGS_WHATS_NEW_STOP_ANALYZER_SCAN_TEXT") },
                                       // @{ @"text": SPKL(@"SETTINGS_WHATS_NEW_PLENTY_MORE_TEXT") },
                                    ]],
        [SPKPagedSheetPage pageWithTitle:SPKL(@"SETTINGS_WHATS_NEW_FIXES_IMPROVEMENTS_TEXT")
                                    body:@""
                                    rows:@[
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_INSTAGRAM_460_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_STORY_LAG_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_SAVED_TAB_CRASH_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_WEB_4K_PHOTOS_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_FEED_AUTOPLAY_459_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_STORY_PREVIEW_SURFACES_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_INBOX_TILE_ROW_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_EXPLORE_GREY_TILES_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_SHARE_SHEET_PINS_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_FIX_TYPING_NOTIFICATIONS_TEXT") },
                                        @{ @"icon": @"subtract", @"text": SPKL(@"SETTINGS_WHATS_NEW_OTHER_BUG_FIXES_UI_IMPROVEMENTS_TEXT") },
                                    ]],
    ];
}

- (NSString *)finishButtonTitle {
    return SPKL(@"SETTINGS_WHATS_NEW_DONE_TEXT");
}

- (BOOL)allowsInteractiveDismiss {
    return YES;
}

@end
