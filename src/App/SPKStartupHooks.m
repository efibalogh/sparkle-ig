#import "SPKStartupHooks.h"

#import "../Utils.h"
#import "../Shared/i18n/SPKLanguagePackUpdater.h"
#import "../Shared/Updates/SPKUpdateChecker.h"
#import "../Shared/Updates/SPKUpdateDownloadPresenter.h"
#import "../Shared/Updates/SPKUpdateDownloader.h"
#import "SPKHookBisect.h"
#import "SPKStabilityGuard.h"
#import "../Features/Tools/SPKNetworkInterceptor.h"

FOUNDATION_EXPORT void SPKInstallLiquidGlassHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallNativeTabBarHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProgressiveBlurHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDebugButtonIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFeedActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHeaderActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFollowingFeedHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallReelsActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallLongformActionButtonHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallLongformConfirmHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallLongformPlaybackControlsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallStoriesActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryButtonRelayoutHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallStoryAudioToggleHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryPlaybackControlsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideAudioUnavailableToastHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideMetaAIStoryCameraHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallStoryAutoSaveHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryOverlayLayoutPassScope(void);
FOUNDATION_EXPORT void SPKInstallDirectAutoSaveHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallMessagesActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallAggregatedMediaActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProfileActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProfilePhotoZoomHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProfileSuggestionsButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSquareGridHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallBackgroundRefreshHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSeenButtonHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallFollowConfirmHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallCreateGroupButtonControlHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallConfirmSendHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSharedLinkCleanupHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallBrowserLinkRoutingHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallShareLongPressCopyHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallShareSheetPinsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallSearchPinsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallRestoreAccountSearchHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideSearchSuggestionsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideMetaAIHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallAccountSwitchHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallAdBlockingEarlyHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryAdBlockingHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFeedFilteringHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFeedFilteringFeedHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallNoSuggestedUsersHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideMuseHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallLikeConfirmHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallTweakFeedHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallTweakStoryHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallTweakReelsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallTweakMessagesHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallTweakGeneralUIHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDownloadNotificationRoutingHooks(void);
FOUNDATION_EXPORT void SPKInstallTweakLaunchCriticalHooks(void);
FOUNDATION_EXPORT void SPKInstallOpenLinkFromClipboardHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideExploreGridHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDisableExploreAutoplayHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallExploreDefaultFeedHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallExploreTapOpensSearchHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallExploreRefreshControlsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideTrendingSearchesHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallCustomFontHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallOLEDDarkModeHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallNavigationHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallSettingsShortcutsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDisableHapticsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstagramToastDesignHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallCopyDescriptionHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallTappableTextLinksHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideRecentSearchesHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSearchBarIconRemapHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDetailedColorPickerHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallEnhancedMediaResolutionHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideMetricsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDisableFeedAutoplayHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFeedRefreshConfirmHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallPostCommentConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSwipeCloseCommentsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallCommentActionsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideCommentGiftsButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideCommentEmojiBarHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallCommentComposerGalleryUploadHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideStoryTrayHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideRepostButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideVisualSearchButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideReelsSocialContextHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDisableHomeButtonRefreshHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDisableStorySeenHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallStickerInteractConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryPollVoteCountsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideReelsHeaderHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallRepostDateHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideReelsViewerCommentBarHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallReelsPlaybackHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallReelsPlaybackControlsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallReelsStopLoopingHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallReelsHoldToPauseHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDisableScrollingReelsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallReelsScrollLockHooksIfLocked(void);
FOUNDATION_EXPORT void SPKInstallReelsAutoScrollDefaultHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFollowIndicatorHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProfileAnalyzerVisitTrackerHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallProfileAnalyzerAutoRefreshIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDisableDMStorySeenHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDisableInstantsCreationHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsActionButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsNavigationBarItemsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallInstantsAutoSaveHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsAllowScreenshotHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsReactionConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsGalleryUploadHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsManualSeenHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInstantsHideInInboxHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallVisualMsgModifierHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallNoSuggestedChatsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallChangeThemeConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFollowRequestConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDisableTypingStatusHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFullLastActiveHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallShhConfirmHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideFriendsMapHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallInboxTileRowHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFakeLocationHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallFriendsMapFakeLocationButtonHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallKeepDeletedMessagesHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHiddenChatsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallPresenceNotificationsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallAccurateActiveStatusHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallCallConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDMAudioMsgConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDMInteractionConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallDMRefreshConfirmHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallCaptureHidingHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileHeaderControlsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileSavedTabHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileGridHideReelsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileExactFollowerCountHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileHighlightReorderHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileReelsSortModeHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallProfileJustWatchedButtonHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallAudioPageDownloadHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDirectMessageMenuHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallNotesActionsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallNotesPauseOtherAudioHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideDirectCallButtonsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideFlagButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallFixDuplicateNotificationsHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallOpenPostNativePushHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallEditsShareFallbackHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallDisableAppIconGestureHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallAppIconResetGuardHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallUnlockStoryPreviewHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallChatPreviewHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallChatPreviewScrollHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallHideViewerPlusButtonHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallSearchStoryViewersHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryVideoStickerHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallHideRecentHighlightsHooksIfEnabled(void);
FOUNDATION_EXPORT void SPKInstallStoryHighlightTrayTrackingHooksIfNeeded(void);
FOUNDATION_EXPORT void SPKInstallKeepOtherAudioPlayingHooksIfNeeded(void);

// Master kill switch: when YES, suppress all feature hook installation, but
// keep the home long-press shortcut so users can still reach Settings to turn
// it back off. Toggling requires a restart (each installer is dispatch_once).
static BOOL SPKShouldSuppressFeatureHooks(void) {
    return [SPKUtils getBoolPref:@"tools_disable_all"] || SPKStabilityGuardIsSafeStartupMode();
}

// Hooks that must always install regardless of the kill switch so users keep
// access to Sparkle Settings (home tab long-press → settings), plus the reels scroll
// block while a commitment lock holds it on.
static void SPKInstallEssentialAccessHooks(void) {
    SPKInstallNavigationHooksIfNeeded();
    SPKInstallSettingsShortcutsHooksIfNeeded();
    SPKInstallReelsScrollLockHooksIfLocked();
}

// Every feature installer below goes through SPK_INSTALL so a single installer
// can be skipped at launch from Settings > Tools > Hook Bisect. Feature prefs
// can't do this: most installers ignore their pref and install unconditionally,
// leaving the swizzle (and its per-layout work) in place with the feature "off".
#define SPK_INSTALL(installer)                                    \
    do {                                                          \
        if (!SPKHookBisectShouldSkipInstaller(#installer))        \
            installer();                                          \
    } while (0)

void SPKInstallLaunchCriticalHooks(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Launch");
    // Installed first so requests made during startup are recorded. A no-op
    // unless recording is on.
    SPK_INSTALL(SPKNetworkInterceptorInstallIfEnabled);
    // A tapped notification can be what launches Instagram, and the tap is delivered
    // before any surface timer fires. Installed regardless of the toggles: a
    // notification posted before the user turned them off can still be tapped.
    SPK_INSTALL(SPKInstallDownloadNotificationRoutingHooks);
    // That tap can also switch accounts, which the per-account state has to follow.
    SPK_INSTALL(SPKInstallAccountSwitchHooksIfNeeded);
    // The presence scheduler is constructed while Instagram builds the user
    // session. Installing this with the delayed Messages surface misses that
    // one-time initializer, leaving the configured refresh interval inert.
    SPK_INSTALL(SPKInstallAccurateActiveStatusHooksIfEnabled);
    // The scroll edge style relies on UIScrollEdgeEffect (iOS 26+ only). The
    // hooks install in every mode and read the style at call time, so changing
    // it applies live; Off makes them pass through.
    if (SYSTEM_VERSION_GREATER_THAN_OR_EQUAL_TO(@"26.0")) {
        SPK_INSTALL(SPKInstallProgressiveBlurHooksIfEnabled);
    }
    // Liquid Glass surface hooks install on any iOS: the tab bar experiment
    // gates reshape the bar into the floating pill even pre-26 (only the glass
    // material is unavailable). The ObjC button hooks inside self-skip when
    // their classes are absent, so this is safe on older systems. They install
    // in every mode: Follow still needs the tab bar behavior hooks.
    SPK_INSTALL(SPKInstallLiquidGlassHooksIfEnabled);
    // Instagram picks its tab bar implementation inside IGTabBarController's
    // init, which runs before any surface timer fires.
    SPK_INSTALL(SPKInstallNativeTabBarHooksIfEnabled);
    SPK_INSTALL(SPKInstallTweakLaunchCriticalHooks);
    SPK_INSTALL(SPKInstallFollowingFeedHooksIfEnabled);
    // Explore's first grid request and the flash cache decide between For You
    // and Not Personalized right after launch, before any surface timer fires.
    SPK_INSTALL(SPKInstallExploreDefaultFeedHooksIfNeeded);
    SPK_INSTALL(SPKInstallAdBlockingEarlyHooksIfEnabled);
    // Instagram starts locating (and the Friends Map uploads) as the session comes
    // up. A fake location installed with the delayed Messages surface would let
    // that first upload carry the real position.
    SPK_INSTALL(SPKInstallFakeLocationHooksIfNeeded);
    SPK_INSTALL(SPKInstallStoryAdBlockingHooksIfEnabled);
    // The audio session manager reads its mode gate once as the user session
    // starts, so the override has to be registered before that.
    SPK_INSTALL(SPKInstallKeepOtherAudioPlayingHooksIfNeeded);
    // Instagram resets the app icon shortly after launch. On a slow cold launch
    // its reset can come before the surface timers fire, so the guard goes in
    // here. Installed in every mode; the stored pick is read on every call.
    SPK_INSTALL(SPKInstallAppIconResetGuardHooksIfNeeded);
    // A share from Edits can be the URL that cold-launches the app, and that URL
    // is delivered while the first scene connects.
    SPK_INSTALL(SPKInstallEditsShareFallbackHooksIfNeeded);
    SPK_INSTALL(SPKInstallNavigationHooksIfNeeded);
    SPK_INSTALL(SPKInstallSettingsShortcutsHooksIfNeeded);
}

void SPKInstallFeedSurfaceHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Feed");
    SPK_INSTALL(SPKInstallTweakFeedHooksIfNeeded);
    SPK_INSTALL(SPKInstallFeedFilteringFeedHooksIfEnabled);
    SPK_INSTALL(SPKInstallFeedActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallHeaderActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallBackgroundRefreshHooksIfEnabled);
    SPK_INSTALL(SPKInstallFeedRefreshConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallLikeConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallDisableFeedAutoplayHooksIfEnabled);
    SPK_INSTALL(SPKInstallPostCommentConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallSwipeCloseCommentsHooksIfEnabled);
    SPK_INSTALL(SPKInstallCommentActionsHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideCommentGiftsButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideCommentEmojiBarHooksIfEnabled);
    SPK_INSTALL(SPKInstallCommentComposerGalleryUploadHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideStoryTrayHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideRecentHighlightsHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideRepostButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallDisableHomeButtonRefreshHooksIfEnabled);
    SPK_INSTALL(SPKInstallCopyDescriptionHooksIfEnabled);
    SPK_INSTALL(SPKInstallTappableTextLinksHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideMetricsHooksIfEnabled);
    SPK_INSTALL(SPKInstallDisableAppIconGestureHooksIfEnabled);
}

void SPKInstallStorySurfaceHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Stories");
    SPK_INSTALL(SPKInstallTweakStoryHooksIfNeeded);
    SPK_INSTALL(SPKInstallFeedFilteringHooksIfEnabled);
    SPK_INSTALL(SPKInstallStoriesActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallStoryButtonRelayoutHooksIfNeeded);
    SPK_INSTALL(SPKInstallStoryAudioToggleHooksIfEnabled);
    SPK_INSTALL(SPKInstallStoryPlaybackControlsHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideAudioUnavailableToastHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideMetaAIStoryCameraHooksIfNeeded);
    SPK_INSTALL(SPKInstallStoryAutoSaveHooksIfEnabled);
    SPK_INSTALL(SPKInstallSeenButtonHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideMetaAIHooksIfEnabled);
    SPK_INSTALL(SPKInstallLikeConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallDisableStorySeenHooksIfNeeded);
    SPK_INSTALL(SPKInstallStickerInteractConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallStoryPollVoteCountsHooksIfEnabled);
    SPK_INSTALL(SPKInstallDetailedColorPickerHooksIfEnabled);
    SPK_INSTALL(SPKInstallUnlockStoryPreviewHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideViewerPlusButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallSearchStoryViewersHooksIfEnabled);
    SPK_INSTALL(SPKInstallStoryVideoStickerHooksIfEnabled);
    // Last, so it wraps every overlay layout hook installed above.
    SPK_INSTALL(SPKInstallStoryOverlayLayoutPassScope);
}

void SPKInstallReelsSurfaceHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Reels");
    SPK_INSTALL(SPKInstallTweakReelsHooksIfNeeded);
    SPK_INSTALL(SPKInstallReelsActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallLongformActionButtonHooksIfNeeded);
    SPK_INSTALL(SPKInstallLongformConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallLongformPlaybackControlsHooksIfNeeded);
    SPK_INSTALL(SPKInstallFeedFilteringHooksIfEnabled);
    SPK_INSTALL(SPKInstallLikeConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallReelsPlaybackHooksIfNeeded);
    SPK_INSTALL(SPKInstallReelsPlaybackControlsHooksIfEnabled);
    SPK_INSTALL(SPKInstallReelsStopLoopingHooksIfNeeded);
    SPK_INSTALL(SPKInstallReelsHoldToPauseHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideReelsHeaderHooksIfEnabled);
    SPK_INSTALL(SPKInstallRepostDateHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideReelsViewerCommentBarHooksIfEnabled);
    SPK_INSTALL(SPKInstallDisableScrollingReelsHooksIfEnabled);
    SPK_INSTALL(SPKInstallReelsAutoScrollDefaultHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideRepostButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideVisualSearchButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideReelsSocialContextHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideMetricsHooksIfEnabled);
    SPK_INSTALL(SPKInstallTappableTextLinksHooksIfEnabled);
}

void SPKInstallMessagesSurfaceHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Messages");
    SPK_INSTALL(SPKInstallTweakMessagesHooksIfNeeded);
    SPK_INSTALL(SPKInstallDirectAutoSaveHooksIfEnabled);
    SPK_INSTALL(SPKInstallMessagesActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallAggregatedMediaActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallSeenButtonHooksIfNeeded);
    SPK_INSTALL(SPKInstallCreateGroupButtonControlHooksIfEnabled);
    SPK_INSTALL(SPKInstallConfirmSendHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideMetaAIHooksIfEnabled);
    SPK_INSTALL(SPKInstallDisableDMStorySeenHooksIfNeeded);
    SPK_INSTALL(SPKInstallDisableInstantsCreationHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsNavigationBarItemsHooksIfNeeded);
    SPK_INSTALL(SPKInstallInstantsAutoSaveHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsAllowScreenshotHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsReactionConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsGalleryUploadHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsManualSeenHooksIfEnabled);
    SPK_INSTALL(SPKInstallInstantsHideInInboxHooksIfEnabled);
    SPK_INSTALL(SPKInstallVisualMsgModifierHooksIfEnabled);
    SPK_INSTALL(SPKInstallNoSuggestedChatsHooksIfEnabled);
    SPK_INSTALL(SPKInstallHiddenChatsHooksIfEnabled);
    SPK_INSTALL(SPKInstallChangeThemeConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallFollowRequestConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallDisableTypingStatusHooksIfEnabled);
    SPK_INSTALL(SPKInstallFullLastActiveHooksIfEnabled);
    SPK_INSTALL(SPKInstallPresenceNotificationsHooksIfEnabled);
    SPK_INSTALL(SPKInstallShhConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideFriendsMapHooksIfEnabled);
    SPK_INSTALL(SPKInstallInboxTileRowHooksIfEnabled);
    SPK_INSTALL(SPKInstallFriendsMapFakeLocationButtonHooksIfNeeded);
    SPK_INSTALL(SPKInstallKeepDeletedMessagesHooksIfEnabled);
    SPK_INSTALL(SPKInstallCallConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallDMAudioMsgConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallDMInteractionConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallDMRefreshConfirmHooksIfEnabled);
    SPK_INSTALL(SPKInstallDirectMessageMenuHooksIfNeeded);
    SPK_INSTALL(SPKInstallNotesActionsHooksIfEnabled);
    SPK_INSTALL(SPKInstallNotesPauseOtherAudioHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideDirectCallButtonsHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideFlagButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallChatPreviewHooksIfEnabled);
    SPK_INSTALL(SPKInstallChatPreviewScrollHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideRecentSearchesHooksIfEnabled);
    SPK_INSTALL(SPKInstallDetailedColorPickerHooksIfEnabled);
    SPK_INSTALL(SPKInstallHeaderActionButtonHooksIfEnabled);
}

void SPKInstallProfileSurfaceHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"Profile");
    SPK_INSTALL(SPKInstallProfileActionButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallProfilePhotoZoomHooksIfEnabled);
    SPK_INSTALL(SPKInstallFollowConfirmHooksIfNeeded);
    SPK_INSTALL(SPKInstallNoSuggestedUsersHooksIfEnabled);
    SPK_INSTALL(SPKInstallProfileSuggestionsButtonHooksIfEnabled);
    SPK_INSTALL(SPKInstallFollowIndicatorHooksIfEnabled);
    SPK_INSTALL(SPKInstallProfileHeaderControlsHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileSavedTabHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileGridHideReelsHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileExactFollowerCountHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileHighlightReorderHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileReelsSortModeHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileJustWatchedButtonHooksIfNeeded);
    SPK_INSTALL(SPKInstallProfileAnalyzerVisitTrackerHooksIfEnabled);
    // Not a hook: re-scans the active account when its last scan is older than the
    // chosen interval.
    SPK_INSTALL(SPKInstallProfileAnalyzerAutoRefreshIfNeeded);
    SPK_INSTALL(SPKInstallStoryHighlightTrayTrackingHooksIfNeeded);
    SPK_INSTALL(SPKInstallSettingsShortcutsHooksIfNeeded);
}

void SPKInstallGeneralUIHooksIfNeeded(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKHookBisectSetCurrentSurface(@"General UI");
    // Not a hook: the language packs already installed ask the catalog whether newer builds of
    // themselves exist. It throttles itself to once a day and delays past launch, so it costs a
    // no-op call here on every other launch.
    [SPKLanguagePackUpdater checkForUpdatesIfDue];
    // Not a hook either: offers a newer Sparkle once launch settles, refreshing the feed when due.
    [SPKUpdateChecker scheduleLaunchCheck];
    // Not a hook: picks an update download back up, or drops one the installed version made obsolete.
    [SPKUpdateDownloadPresenter startObserving];
    [SPKUpdateDownloader restoreIfNeeded];
    SPK_INSTALL(SPKInstallTweakGeneralUIHooksIfNeeded);
    // Not a hook: shows the floating debug button from Tools > Diagnostics.
    SPK_INSTALL(SPKInstallDebugButtonIfEnabled);
    SPK_INSTALL(SPKInstallSharedLinkCleanupHooksIfEnabled);
    // Installed regardless of the setting: the mode is read on every browser launch.
    SPK_INSTALL(SPKInstallBrowserLinkRoutingHooksIfNeeded);
    SPK_INSTALL(SPKInstallShareLongPressCopyHooksIfNeeded);
    SPK_INSTALL(SPKInstallShareSheetPinsHooksIfNeeded);
    SPK_INSTALL(SPKInstallSearchPinsHooksIfNeeded);
    SPK_INSTALL(SPKInstallRestoreAccountSearchHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideSearchSuggestionsHooksIfNeeded);
    SPK_INSTALL(SPKInstallHideMetaAIHooksIfEnabled);
    // Installed regardless of the toggles: both are read at call time.
    SPK_INSTALL(SPKInstallHideMuseHooksIfNeeded);
    SPK_INSTALL(SPKInstallNoSuggestedUsersHooksIfEnabled);
    SPK_INSTALL(SPKInstallOpenLinkFromClipboardHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideExploreGridHooksIfEnabled);
    // Installed regardless of the setting: it is read on every playback event.
    SPK_INSTALL(SPKInstallDisableExploreAutoplayHooksIfNeeded);
    // Installed regardless of the setting: it is read on every Explore tap.
    SPK_INSTALL(SPKInstallExploreTapOpensSearchHooksIfNeeded);
    // Installed regardless of the settings: both are read at call time.
    SPK_INSTALL(SPKInstallExploreRefreshControlsHooksIfNeeded);
    SPK_INSTALL(SPKInstallSquareGridHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideTrendingSearchesHooksIfEnabled);
    SPK_INSTALL(SPKInstallCustomFontHooksIfEnabled);
    SPK_INSTALL(SPKInstallOLEDDarkModeHooksIfEnabled);
    SPK_INSTALL(SPKInstallNavigationHooksIfNeeded);
    SPK_INSTALL(SPKInstallSettingsShortcutsHooksIfNeeded);
    SPK_INSTALL(SPKInstallDisableHapticsHooksIfEnabled);
    // Installed in every mode (iOS 26+ only): the mode is read on every call.
    SPK_INSTALL(SPKInstallInstagramToastDesignHooksIfNeeded);
    SPK_INSTALL(SPKInstallCopyDescriptionHooksIfEnabled);
    SPK_INSTALL(SPKInstallHideRecentSearchesHooksIfEnabled);
    SPK_INSTALL(SPKInstallSearchBarIconRemapHooksIfNeeded);
    SPK_INSTALL(SPKInstallEnhancedMediaResolutionHooksIfEnabled);
    SPK_INSTALL(SPKInstallAudioPageDownloadHooksIfNeeded);
    SPK_INSTALL(SPKInstallCaptureHidingHooksIfNeeded);
    SPK_INSTALL(SPKInstallFixDuplicateNotificationsHooksIfNeeded);
    SPK_INSTALL(SPKInstallOpenPostNativePushHooksIfNeeded);
}

void SPKInstallEnabledFeatureHooks(void) {
    if (SPKShouldSuppressFeatureHooks()) {
        SPKInstallEssentialAccessHooks();
        return;
    }
    SPKInstallGeneralUIHooksIfNeeded();
    SPKInstallFeedSurfaceHooksIfNeeded();
    SPKInstallStorySurfaceHooksIfNeeded();
    SPKInstallReelsSurfaceHooksIfNeeded();
    SPKInstallMessagesSurfaceHooksIfNeeded();
    SPKInstallProfileSurfaceHooksIfNeeded();
}
