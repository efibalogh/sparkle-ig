#import "SPKNotificationPillView.h"
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadLibrary;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadShare;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyDownloadLink;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyMedia;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadGallery;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAllLibrary;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAllShare;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAllGallery;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAllClipboard;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAllLinks;
FOUNDATION_EXPORT NSString *const kSPKNotificationExpand;
FOUNDATION_EXPORT NSString *const kSPKNotificationViewThumbnail;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyCaption;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyLink;
FOUNDATION_EXPORT NSString *const kSPKNotificationOpenTopicSettings;
FOUNDATION_EXPORT NSString *const kSPKNotificationRepost;

FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAudio;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAudioShare;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadAudioGallery;
FOUNDATION_EXPORT NSString *const kSPKNotificationPlayAudio;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyAudioURL;

FOUNDATION_EXPORT NSString *const kSPKNotificationStoryMarkSeen;
FOUNDATION_EXPORT NSString *const kSPKNotificationStorySeenUserRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationStoryMentionsSheet;
FOUNDATION_EXPORT NSString *const kSPKNotificationStoryAutoSave;
FOUNDATION_EXPORT NSString *const kSPKNotificationStoryAutoSaveUserRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationAutoSaveSummary;
FOUNDATION_EXPORT NSString *const kSPKNotificationAutoSavePending;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectVisualMarkSeen;
FOUNDATION_EXPORT NSString *const kSPKNotificationThreadMessagesMarkSeen;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectSeenReceiptBlocked;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectThreadSeenRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectHiddenChat;
FOUNDATION_EXPORT NSString *const kSPKNotificationShareSheetPin;
FOUNDATION_EXPORT NSString *const kSPKNotificationSearchPin;
FOUNDATION_EXPORT NSString *const kSPKNotificationClipboardUsername;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectAutoSave;
FOUNDATION_EXPORT NSString *const kSPKNotificationDirectAutoSaveThreadRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationUnsentMessage;
FOUNDATION_EXPORT NSString *const kSPKNotificationUnsentReaction;
FOUNDATION_EXPORT NSString *const kSPKNotificationPresenceOnline;
FOUNDATION_EXPORT NSString *const kSPKNotificationPresenceOffline;
FOUNDATION_EXPORT NSString *const kSPKNotificationPresenceTyping;
FOUNDATION_EXPORT NSString *const kSPKNotificationPresenceRead;
FOUNDATION_EXPORT NSString *const kSPKNotificationPresenceUserRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationInstantsUpload;
FOUNDATION_EXPORT NSString *const kSPKNotificationSparkleUpdateDownload;
FOUNDATION_EXPORT NSString *const kSPKNotificationInstantsAutoSave;
FOUNDATION_EXPORT NSString *const kSPKNotificationInstantsAutoSaveUserRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationInstantsMarkSeen;

FOUNDATION_EXPORT NSString *const kSPKNotificationProfileCopyInfo;
FOUNDATION_EXPORT NSString *const kSPKNotificationProfileJustWatched;
FOUNDATION_EXPORT NSString *const kSPKNotificationProfileAnalyzerComplete;
FOUNDATION_EXPORT NSString *const kSPKNotificationProfileStorySeenUserRule;
FOUNDATION_EXPORT NSString *const kSPKNotificationProfileMessagesSeenUserRule;

FOUNDATION_EXPORT NSString *const kSPKNotificationMediaPreviewSavePhotos;
FOUNDATION_EXPORT NSString *const kSPKNotificationMediaPreviewSaveGallery;
FOUNDATION_EXPORT NSString *const kSPKNotificationMediaPreviewShare;
FOUNDATION_EXPORT NSString *const kSPKNotificationMediaPreviewCopy;
FOUNDATION_EXPORT NSString *const kSPKNotificationMediaPreviewDeleteGallery;

FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryOpenOriginal;
FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryOpenProfile;
FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryDeleteFile;
FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryDeleteSelected;
FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryBulkDelete;
FOUNDATION_EXPORT NSString *const kSPKNotificationGalleryImport;

FOUNDATION_EXPORT NSString *const kSPKNotificationSettingsExport;
FOUNDATION_EXPORT NSString *const kSPKNotificationSettingsImport;
FOUNDATION_EXPORT NSString *const kSPKNotificationSettingsClearCache;
FOUNDATION_EXPORT NSString *const kSPKNotificationDownloadHistoryClear;
FOUNDATION_EXPORT NSString *const kSPKNotificationDeletedMessagesClear;
FOUNDATION_EXPORT NSString *const kSPKNotificationProfileAnalyzerClear;
FOUNDATION_EXPORT NSString *const kSPKNotificationLocalSeenReset;
FOUNDATION_EXPORT NSString *const kSPKNotificationPasscodeChanged;
FOUNDATION_EXPORT NSString *const kSPKNotificationLanguagePackUpdate;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyDescription;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyNoteText;
FOUNDATION_EXPORT NSString *const kSPKNotificationStoryMentionsCopyUsername;
FOUNDATION_EXPORT NSString *const kSPKNotificationFakeLocation;
FOUNDATION_EXPORT NSString *const kSPKNotificationShareLongPressCopyLink;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyComment;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyGIFLink;
FOUNDATION_EXPORT NSString *const kSPKNotificationCopyGIFTitle;
FOUNDATION_EXPORT NSString *const kSPKNotificationMediaEncodingLogs;
FOUNDATION_EXPORT NSString *const kSPKNotificationNetworkInterceptor;
FOUNDATION_EXPORT NSString *const kSPKNotificationNotificationSupport;
FOUNDATION_EXPORT NSString *const kSPKNotificationFlexUnavailable;
FOUNDATION_EXPORT NSString *const kSPKNotificationPillDurationKey;
FOUNDATION_EXPORT NSString *const kSPKNotificationPillGlowEnabledKey;
FOUNDATION_EXPORT NSString *const kSPKNotificationPillLiquidGlassEnabledKey;
FOUNDATION_EXPORT NSString *const kSPKNotificationProgressSubtitleStyleKey;
FOUNDATION_EXPORT NSString *const kSPKNotificationPillPositionKey;
FOUNDATION_EXPORT NSString *const kSPKNotificationStyleKey;

#ifdef __cplusplus
extern "C" {
#endif

// How a notification group reports: a banner with a haptic, a banner alone, a haptic
// alone, or nothing. Errors ignore the mode and always show a banner; their haptic
// follows kSPKNotificationErrorHapticKey.
typedef NS_ENUM(NSInteger, SPKNotificationMode) {
    SPKNotificationModeBannerAndHaptic = 0,
    SPKNotificationModeBannerOnly,
    SPKNotificationModeHapticOnly,
    SPKNotificationModeOff,
};

// Stored values of a group's mode preference.
FOUNDATION_EXPORT NSString *const kSPKNotificationModeValueAll;
FOUNDATION_EXPORT NSString *const kSPKNotificationModeValueBanner;
FOUNDATION_EXPORT NSString *const kSPKNotificationModeValueHaptic;
FOUNDATION_EXPORT NSString *const kSPKNotificationModeValueOff;
FOUNDATION_EXPORT NSString *const kSPKNotificationErrorHapticKey;

// Every group, in display order. Each entry: @"group" (stable id), @"title",
// @"iconName", @"kind" (@"confirmation" or @"event"), @"footer" (help text) and
// @"identifiers" (the notification identifiers it covers).
NSArray<NSDictionary *> *SPKNotificationGroups(void);
// Group id -> identifiers it covers. Safe to call before localization is ready.
NSDictionary<NSString *, NSArray<NSString *> *> *SPKNotificationGroupMembership(void);
// Preference key holding a group's mode (`notifs_group_<group>`).
NSString *SPKNotificationGroupModeKey(NSString *group);
NSDictionary<NSString *, id> *SPKNotificationDefaultPreferences(void);
SPKNotificationMode SPKNotificationModeForIdentifier(NSString *identifier);
// A non-error banner shows for this identifier. Gates progress pills too.
BOOL SPKNotificationIsEnabled(NSString *identifier);
// Any feedback at all (banner or haptic). Use it to decide whether work that only
// exists to produce a notification is worth doing.
BOOL SPKNotificationIsActive(NSString *identifier);
// The identifier belongs to an event group (activity, unsent, auto-save, ...) rather
// than a confirmation of something the user just did.
BOOL SPKNotificationIdentifierIsEvent(NSString *identifier);
NSTimeInterval SPKNotificationPillDuration(void);
// Notifications render as Instagram's own toast view instead of Sparkle's pill. Read
// when a notification is created, so the setting applies to the next one.
BOOL SPKNotificationUsesInstagramStyle(void);
// Glyph size for the Instagram style, which draws its icon larger than the pill.
static CGFloat const kSPKNotificationInstagramIconSize = 24.0;
// The glyph for a notification icon in the given style. The pill sets its glyph on a
// coloured badge, so it takes the filled variants; the Instagram toast has no badge
// and takes Instagram's outline variant of the same glyph, as its own toasts do.
UIImage *_Nullable SPKNotificationIconNamed(NSString *_Nullable iconResource, BOOL instagramStyle);
void SPKNotificationTriggerHaptic(NSString *identifier, SPKNotificationTone tone);
SPKNotificationTone SPKNotificationToneForIconResource(NSString *_Nullable iconResource);

void SPKNotify(NSString *identifier,
               NSString *title,
               NSString *_Nullable subtitle,
               NSString *_Nullable iconResource,
               SPKNotificationTone tone);

// As SPKNotify, but the pill runs `onTap` when tapped (then dismisses). Used to
// jump from a toast to a relevant screen (e.g. the deleted-messages log).
void SPKNotifyTappable(NSString *identifier,
                       NSString *title,
                       NSString *_Nullable subtitle,
                       NSString *_Nullable iconResource,
                       SPKNotificationTone tone,
                       void (^_Nullable onTap)(void));

SPKNotificationPillView *_Nullable SPKNotifyProgress(NSString *identifier,
                                                     NSString *_Nullable title,
                                                     void (^_Nullable onCancel)(void));

#ifdef __cplusplus
}
#endif

@interface SPKNotificationCenter : NSObject
+ (instancetype)shared;
- (void)notifyIdentifier:(NSString *)identifier
                   title:(NSString *)title
                subtitle:(nullable NSString *)subtitle
            iconResource:(nullable NSString *)iconResource
                    tone:(SPKNotificationTone)tone;
- (nullable SPKNotificationPillView *)beginProgressForIdentifier:(NSString *)identifier
                                                           title:(nullable NSString *)title
                                                        onCancel:(nullable void (^)(void))onCancel;
- (SPKNotificationPillView *)beginUnmanagedProgressWithTitle:(nullable NSString *)title
                                                    onCancel:(nullable void (^)(void))onCancel;
// As above, but marks the pill as transient: it covers preparatory work that runs
// before the real flow starts (e.g. the 4K candidate fetch). It morphs into the real
// progress pill if a download picks it up, and -dismissTransientProgressPill clears it
// if the flow instead stops to ask the user something or bails.
- (SPKNotificationPillView *)beginTransientProgressWithTitle:(nullable NSString *)title
                                                    onCancel:(nullable void (^)(void))onCancel;
- (void)dismissTransientProgressPill;
// YES while a progress pill is on screen, whatever it shows. Starting progress adopts that
// pill, so a long flow that must not share it with another (which keeps writing to it) can
// check first. Main thread only.
- (BOOL)isShowingProgressPill;
@end

NS_ASSUME_NONNULL_END
