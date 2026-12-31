#import <UIKit/UIKit.h>

#import "../Shared/ActionButton/ActionButtonCore.h"
#import "../Shared/ActionButton/SPKActionMenuSection.h"
#import "../Shared/AutoSave/SPKAutoSaveFilter.h"
#import "SPKSetting.h"

NS_ASSUME_NONNULL_BEGIN

NSDictionary *SPKTopicSection(NSString *header, NSArray *rows, NSString *_Nullable footer);
/// Overrides where a section's help text is shown, for the cases the row count
/// gets wrong. By default a header group with two or more explained rows gets an
/// info button and a group with one keeps a plain footer; pass YES to force the
/// button (the group still needs a header to host it) or NO to force the footer.
NSDictionary *SPKTopicSectionWithInfoSheet(NSDictionary *section, BOOL usesInfoSheet);
/// Gives a section a footer read each time it is drawn, for a state that changes.
NSDictionary *SPKTopicSectionWithFooterProvider(NSDictionary *section, NSString *_Nullable (^provider)(void));
FOUNDATION_EXPORT CGFloat const SPKSettingsCellIconPointSize;
UIImage *SPKSettingsIcon(NSString *name);
UIImage *SPKSettingsSystemIcon(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight);
/// Playback controls row icon; IG builds without the speed glyph (410) get an SF Symbol.
UIImage *SPKSettingsPlaybackIcon(void);
/// Tap row icon (a pointing hand); IG builds without the glyph (410) get an SF Symbol.
UIImage *SPKSettingsTapIcon(void);
SPKSetting *SPKSettingApplyIconTint(SPKSetting *setting, UIColor *_Nullable tintColor);
/// Attaches `helpText` to a row built inline inside a section's row array.
SPKSetting *SPKSettingWithHelp(SPKSetting *setting, NSString *helpText);
SPKSetting *SPKSettingApplySelectedMenuIcon(SPKSetting *setting, UIImage *_Nullable fallbackIcon);
SPKSetting *SPKTopicNavigationSetting(NSString *title, NSString *iconName, CGFloat iconSize, NSArray *sections);
SPKSetting *SPKActionButtonDefaultActionNavigationSetting(SPKActionButtonSource source);
SPKSetting *SPKActionButtonConfigurationNavigationSetting(SPKActionButtonSource source, NSString *topicTitle, NSArray<NSString *> *supportedActions, NSArray<SPKActionMenuSection *> *defaultSections);
UIMenu *SPKReelsTapControlMenu(void);
UIMenu *SPKReelsAutoScrollDefaultMenu(void);
UIMenu *SPKProfileReelsSortModeMenu(void);
UIMenu *SPKProfileGridFilterModeMenu(void);
/// "Keep Speed For" choices for a playback controls scope key (`stories_playback_speed_scope`, ...).
UIMenu *SPKPlaybackSpeedScopeMenu(NSString *defaultsKey);
UIMenu *SPKMainFeedModeMenu(void);
UIMenu *SPKExploreFeedModeMenu(void);
UIMenu *SPKExploreTabTapMenu(void);
UIMenu *SPKSeenButtonPositionMenu(void);
UIMenu *SPKHiddenChatsRevealResetMenu(void);
UIMenu *SPKMessagePreviewSizeMenu(void);
UIMenu *SPKLastActiveFormatMenu(void);
UIMenu *SPKLiquidGlassModeMenu(void);
UIMenu *SPKLiquidGlassTabBarStateMenu(void);
UIMenu *SPKScrollEdgeStyleMenu(void);
UIMenu *SPKStoryManualSeenModeMenu(void);
UIMenu *SPKSwipeCloseCommentsDirectionMenu(void);
UIMenu *SPKLinkOpeningModeMenu(void);
UIMenu *SPKCacheAutoClearMenu(void);
/// When NEW pills on settings rows go away: once seen, at the next release, or never shown.
UIMenu *SPKSettingsNewBadgesMenu(void);
UIMenu *SPKNotificationProgressSubtitleStyleMenu(void);
UIMenu *SPKNotificationStyleMenu(void);
UIMenu *SPKInstagramToastDesignMenu(void);
UIMenu *SPKNotificationPillPositionMenu(void);
/// Banner and Haptic / Banner Only / Haptic Only / Off for a notification group's mode key.
UIMenu *SPKNotificationModeMenu(NSString *defaultsKey);
UIMenu *SPKMediaVideoQualityMenu(void);
UIMenu *SPKMediaPhotoQualityMenu(void);
UIMenu *SPKAutoSaveDestinationMenu(void);
UIMenu *SPKAutoSaveVideoQualityMenu(void);
UIMenu *SPKAutoSavePhotoQualityMenu(void);
UIMenu *SPKAutoSaveFilterModeMenu(NSString *filterModeKey, SPKAutoSaveFilterSubject subject);
UIMenu *SPKStoryAutoSaveFilterModeMenu(void);
SPKSetting *SPKFeedHeaderButtonDefaultActionNavigationSetting(void);

/// The view controller a settings row should present from: the topmost presented
/// controller, which is normally the navigation controller wrapping the page.
UIViewController *SPKSettingsTopPresenter(void);

/// Reloads whichever settings page is on screen behind `presenter`, so rows whose
/// enabled state depends on something outside NSUserDefaults (a keychain-backed lock,
/// for one) redraw after the flow that changed it finishes.
void SPKSettingsReloadPresenter(UIViewController *presenter);

NS_ASSUME_NONNULL_END
