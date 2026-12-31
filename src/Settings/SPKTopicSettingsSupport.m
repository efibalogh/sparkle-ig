#import "SPKSettingsInfoSheetViewController.h"
#import "SPKNewBadges.h"
#import "SPKStrings.h"
#import "SPKTopicSettingsSupport.h"
#import "../Features/Feed/HeaderActionButton.h"
#import "SPKHeaderButtonDefaultActionPickerViewController.h"
#import "../Shared/UI/SPKNotificationCenter.h"
#import "SPKActionButtonDefaultActionPickerViewController.h"
#import "SPKBulkActionMenuEditViewController.h"
#import "SPKEditActionsListViewController.h"
#import "SPKPreferences.h"
#import "SPKSettingsViewController.h"

#import "../AssetUtils.h"
#import "../Shared/AutoSave/SPKAutoSave.h"
#import "../Shared/ActionButton/SPKActionButtonConfiguration.h"
#import "../Shared/ActionButton/SPKActionDescriptor.h"
#import "../Utils.h"

CGFloat const SPKSettingsCellIconPointSize = 24.0;

UIViewController *SPKSettingsTopPresenter(void) {
    UIViewController *presenter = UIApplication.sharedApplication.keyWindow.rootViewController;
    while (presenter.presentedViewController)
        presenter = presenter.presentedViewController;
    return presenter;
}

void SPKSettingsReloadPresenter(UIViewController *presenter) {
    SPKSettingsViewController *settingsVC = nil;
    if ([presenter isKindOfClass:SPKSettingsViewController.class]) {
        settingsVC = (SPKSettingsViewController *)presenter;
    } else if ([presenter isKindOfClass:UINavigationController.class]) {
        UIViewController *top = ((UINavigationController *)presenter).topViewController;
        if ([top isKindOfClass:SPKSettingsViewController.class])
            settingsVC = (SPKSettingsViewController *)top;
    }
    [settingsVC.tableView reloadData];
}

NSDictionary *SPKTopicSection(NSString *header, NSArray *rows, NSString *footer) {
    NSMutableDictionary *section = [@{
        @"header" : header ?: @"",
        @"rows" : rows ?: @[]
    } mutableCopy];

    if (footer.length > 0) {
        section[@"footer"] = footer;
    }

    return [section copy];
}

NSDictionary *SPKTopicSectionWithInfoSheet(NSDictionary *section, BOOL usesInfoSheet) {
    if (![section isKindOfClass:[NSDictionary class]])
        return section;

    NSMutableDictionary *overridden = [section mutableCopy];
    overridden[SPKTopicSectionInfoSheetKey] = @(usesInfoSheet);
    return [overridden copy];
}

NSDictionary *SPKTopicSectionWithFooterProvider(NSDictionary *section, NSString * (^provider)(void)) {
    NSMutableDictionary *live = [section mutableCopy];
    live[SPKTopicSectionFooterProviderKey] = [provider copy];
    return [live copy];
}

UIImage *SPKSettingsIcon(NSString *name) {
    return [SPKAssetUtils instagramIconNamed:name pointSize:SPKSettingsCellIconPointSize];
}

// SPKSettingsIcon substitutes a placeholder for a missing glyph, so the glyph is
// looked up without one to know when to fall back to the SF Symbol.
static UIImage *SPKSettingsIconWithSystemFallback(NSString *name, NSString *systemName, UIImageSymbolWeight weight) {
    UIImage *glyph = [SPKAssetUtils resolvedImageNamed:name
                                             pointSize:SPKSettingsCellIconPointSize
                                                weight:UIImageSymbolWeightRegular
                                                source:SPKResolvedImageSourceInstagramIcon
                                         renderingMode:UIImageRenderingModeAlwaysTemplate];
    return glyph ?: SPKSettingsSystemIcon(systemName, SPKSettingsCellIconPointSize, weight);
}

UIImage *SPKSettingsPlaybackIcon(void) {
    return SPKSettingsIconWithSystemFallback(@"playback", @"speedometer", UIImageSymbolWeightRegular);
}

UIImage *SPKSettingsTapIcon(void) {
    return SPKSettingsIconWithSystemFallback(@"tap", @"hand.point.up", UIImageSymbolWeightSemibold);
}

UIImage *SPKSettingsSystemIcon(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight) {
    UIImage *symbol = [SPKAssetUtils resolvedImageNamed:name
                                              pointSize:pointSize
                                                 weight:weight
                                                 source:SPKResolvedImageSourceSystemSymbol
                                          renderingMode:UIImageRenderingModeAlwaysTemplate];
    if (!symbol)
        return nil;

    // SF Symbols size by cap-height, so a wide/tall glyph (e.g.
    // button.vertical.right.press) renders to a larger bounding box than the
    // IG asset icons, which are a fixed square. Aspect-fit the symbol into the
    // same square canvas so it lines up with the other settings rows.
    CGFloat side = SPKSettingsCellIconPointSize;
    CGSize canvasSize = CGSizeMake(side, side);
    CGSize sourceSize = symbol.size;
    if (sourceSize.width <= 0.0 || sourceSize.height <= 0.0) {
        return symbol;
    }

    CGFloat scale = MIN(canvasSize.width / sourceSize.width, canvasSize.height / sourceSize.height);
    CGSize drawSize = CGSizeMake(sourceSize.width * scale, sourceSize.height * scale);
    CGRect drawRect = CGRectMake((canvasSize.width - drawSize.width) / 2.0,
                                 (canvasSize.height - drawSize.height) / 2.0,
                                 drawSize.width,
                                 drawSize.height);

    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:canvasSize format:format];
    UIImage *normalized = [renderer imageWithActions:^(UIGraphicsImageRendererContext *_Nonnull context) {
        (void)context;
        [symbol drawInRect:CGRectIntegral(drawRect)];
    }];
    return [normalized imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

SPKSetting *SPKSettingWithHelp(SPKSetting *setting, NSString *helpText) {
    setting.helpText = helpText;
    return setting;
}

SPKSetting *SPKSettingApplyIconTint(SPKSetting *setting, UIColor *tintColor) {
    setting.iconTintColor = tintColor;
    return setting;
}

static UIImage *SPKSelectedMenuIconInMenu(UIMenu *menu) {
    for (UIMenuElement *element in menu.children) {
        if ([element isKindOfClass:[UIMenu class]]) {
            UIImage *icon = SPKSelectedMenuIconInMenu((UIMenu *)element);
            if (icon)
                return icon;
            continue;
        }

        if (![element isKindOfClass:[UICommand class]])
            continue;
        UICommand *command = (UICommand *)element;
        NSDictionary *propertyList = command.propertyList;
        NSString *defaultsKey = propertyList[@"defaultsKey"];
        NSString *value = propertyList[@"value"];
        NSString *iconName = propertyList[@"iconName"];
        if (defaultsKey.length == 0 || value.length == 0 || iconName.length == 0)
            continue;

        // Read through the namespaced accessor so the selected-icon lookup
        // matches how menuChanged: writes (per-account effective key). A raw
        // standardUserDefaults read misses the value when per-account prefs are
        // enabled, leaving the cell stuck on its fallback icon.
        NSString *saved = [SPKUtils getStringPref:defaultsKey];
        if ([saved isEqualToString:value]) {
            return SPKSettingsIcon(iconName);
        }
    }

    return nil;
}

SPKSetting *SPKSettingApplySelectedMenuIcon(SPKSetting *setting, UIImage *fallbackIcon) {
    __weak SPKSetting *weakSetting = setting;
    setting.iconProvider = ^UIImage * {
        SPKSetting *strongSetting = weakSetting;
        if (!strongSetting)
            return fallbackIcon;
        return SPKSelectedMenuIconInMenu(strongSetting.baseMenu) ?: fallbackIcon ?
                                                                                 : strongSetting.icon;
    };
    return setting;
}

SPKSetting *SPKTopicNavigationSetting(NSString *title, NSString *iconName, CGFloat iconSize, NSArray *sections) {
    CGFloat resolvedIconSize = iconSize > 0.0 ? iconSize : SPKSettingsCellIconPointSize;
    return SPKSettingApplyIconTint([SPKSetting navigationCellWithTitle:title
                                                              subtitle:@""
                                                                  icon:[SPKAssetUtils instagramIconNamed:iconName pointSize:resolvedIconSize]
                                                           navSections:sections],
                                   [SPKUtils SPKColor_InstagramPrimaryText]);
}

SPKSetting *SPKActionButtonDefaultActionNavigationSetting(SPKActionButtonSource source) {
    SPKSetting *setting = [SPKSetting navigationCellWithTitle:SPKL(@"SPKTOPICSETTINGSSUPPORT_GENERAL_DEFAULT_TAP_ACTION_TITLE")
                                                     subtitle:@""
                                                         icon:SPKSettingsIcon(@"action")
                                               viewController:[[SPKActionButtonDefaultActionPickerViewController alloc] initWithSource:source]];
    setting.accessoryTextProvider = ^NSString * {
        return SPKActionButtonDefaultActionTitleForSource(source);
    };
    setting.iconProvider = ^UIImage * {
        return SPKSettingsIcon(SPKActionButtonDefaultActionIconNameForSource(source));
    };
    return setting;
}

static UICommand *SPKMenuCommand(NSString *title, NSString *imageName, NSString *fallback, NSString *defaultsKey, NSString *value, BOOL requiresRestart) {
    NSMutableDictionary *propertyList = [@{
        @"defaultsKey" : defaultsKey,
        @"value" : value
    } mutableCopy];

    if (requiresRestart) {
        propertyList[@"requiresRestart"] = @YES;
    }
    if (imageName.length > 0) {
        propertyList[@"iconName"] = imageName;
    }

    UIImage *image = [SPKAssetUtils resolvedImageNamed:imageName
                                    fallbackSystemName:fallback
                                             pointSize:22.0
                                                weight:UIImageSymbolWeightRegular
                                                source:(imageName.length > 0 ? SPKResolvedImageSourceInstagramIcon : SPKResolvedImageSourceSystemSymbol)
                                         renderingMode:UIImageRenderingModeAlwaysTemplate];

    return [UICommand commandWithTitle:title
                                 image:image
                                action:@selector(menuChanged:)
                          propertyList:[propertyList copy]];
}

SPKSetting *SPKActionButtonConfigurationNavigationSetting(SPKActionButtonSource source, NSString *topicTitle, NSArray<NSString *> *supportedActions, NSArray<SPKActionMenuSection *> *defaultSections) {
    SPKEditActionsListViewController *controller = [[SPKEditActionsListViewController alloc] initWithSource:source topicTitle:topicTitle];
    (void)supportedActions;
    (void)defaultSections;
    SPKSetting *setting = [SPKSetting navigationCellWithTitle:SPKL(@"SPKTOPICSETTINGSSUPPORT_GENERAL_CONFIGURE_ACTIONS_TITLE")
                                                     subtitle:@""
                                                         icon:SPKSettingsIcon(@"slider")
                                               viewController:controller];
    setting.addedContentItems = SPKNewBadgeActionItemsForSource(source);
    return setting;
}

UIMenu *SPKReelsTapControlMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"reels_tap_control", @"default", YES),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_PAUSE_PLAY"), nil, nil, @"reels_tap_control", @"pause", YES),
                         SPKMenuCommand(SPKL(@"MENU_MUTE_UNMUTE"), nil, nil, @"reels_tap_control", @"mute", YES)
                     ]]
    ]];
}

UIMenu *SPKReelsAutoScrollDefaultMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"reels_auto_scroll_default", @"default", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_ON"), nil, nil, @"reels_auto_scroll_default", @"on", NO),
                         SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"reels_auto_scroll_default", @"off", NO)
                     ]]
    ]];
}

UIMenu *SPKProfileGridFilterModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"profile_grid_filter", @"off", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"PROFILE_TABS_GRID_FILTER_ALL_OPTION"), nil, nil, @"profile_grid_filter", @"all", NO),
                         SPKMenuCommand(SPKL(@"PROFILE_TABS_GRID_FILTER_POSTS_ONLY_OPTION"), nil, nil, @"profile_grid_filter", @"posts", NO)
                     ]]
    ]];
}

UIMenu *SPKProfileReelsSortModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"profile_reels_sort_mode", @"default", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_ON"), nil, nil, @"profile_reels_sort_mode", @"on", NO),
                         SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"profile_reels_sort_mode", @"off", NO)
                     ]]
    ]];
}

UIMenu *SPKPlaybackSpeedScopeMenu(NSString *defaultsKey) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"PLAYBACK_PANEL_SCOPE_VIDEO"), nil, nil, defaultsKey, @"video", NO),
        SPKMenuCommand(SPKL(@"PLAYBACK_PANEL_SCOPE_SESSION"), nil, nil, defaultsKey, @"session", NO),
        SPKMenuCommand(SPKL(@"PLAYBACK_PANEL_SCOPE_ALWAYS"), nil, nil, defaultsKey, @"always", NO)
    ]];
}

UIMenu *SPKMainFeedModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_FOR_YOU"), @"heart", nil, @"feed_mode", @"default", YES),
        SPKMenuCommand(SPKL(@"MENU_FOLLOWING"), @"users", nil, @"feed_mode", @"following", YES)
    ]];
}

UIMenu *SPKExploreFeedModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_FOR_YOU"), @"user_circle", nil, @"explore_feed_mode", @"default", NO),
        SPKMenuCommand(SPKL(@"EXPLORE_DEFAULT_FEED_NOT_PERSONALIZED_OPTION"), @"globe", nil, @"explore_feed_mode", @"non_personalized", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"EXPLORE_DEFAULT_FEED_REMEMBER_LAST_OPTION"), @"history", nil, @"explore_feed_mode", @"remember", NO)
                     ]]
    ]];
}

UIMenu *SPKExploreTabTapMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"explore_tab_tap_action", @"default", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"EXPLORE_TAB_TAP_SCROLL_TOP_OPTION"), nil, nil, @"explore_tab_tap_action", @"scroll_top", NO),
                         SPKMenuCommand(SPKL(@"EXPLORE_TAB_TAP_SEARCH_OPTION"), nil, nil, @"explore_tab_tap_action", @"search", NO),
                         SPKMenuCommand(SPKL(@"EXPLORE_TAB_TAP_SCROLL_THEN_SEARCH_OPTION"), nil, nil, @"explore_tab_tap_action", @"scroll_then_search", NO)
                     ]]
    ]];
}

UIMenu *SPKLinkOpeningModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"general_link_opening_mode", @"default", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"COMMON_LINK_OPEN_IN_APP_BROWSER_TEXT"), nil, nil, @"general_link_opening_mode", @"in_app", NO),
                         SPKMenuCommand(SPKL(@"COMMON_LINK_OPEN_SAFARI_TEXT"), nil, nil, @"general_link_opening_mode", @"safari", NO),
                         SPKMenuCommand(SPKL(@"COMMON_LINK_OPEN_ALWAYS_ASK_TEXT"), nil, nil, @"general_link_opening_mode", @"ask", NO)
                     ]]
    ]];
}

UIMenu *SPKSeenButtonPositionMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_TOP"), @"arrow_up", nil, @"msgs_seen_button_position", @"top", NO),
        SPKMenuCommand(SPKL(@"MENU_BOTTOM"), @"arrow_down", nil, @"msgs_seen_button_position", @"bottom", NO)
    ]];
}

UIMenu *SPKHiddenChatsRevealResetMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_LEAVING_THE_INBOX"), nil, nil, @"msgs_hidden_chats_reveal_reset", @"leave_inbox", NO),
        SPKMenuCommand(SPKL(@"MENU_APP_BACKGROUNDED"), nil, nil, @"msgs_hidden_chats_reveal_reset", @"background", NO),
        SPKMenuCommand(SPKL(@"MENU_MANUALLY"), nil, nil, @"msgs_hidden_chats_reveal_reset", @"never", NO)
    ]];
}

UIMenu *SPKMessagePreviewSizeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MESSAGES_MESSAGING_PREVIEW_SIZE_SMALL"), nil, nil, @"msgs_chat_preview_size", @"small", NO),
        SPKMenuCommand(SPKL(@"MESSAGES_MESSAGING_PREVIEW_SIZE_MEDIUM"), nil, nil, @"msgs_chat_preview_size", @"medium", NO),
        SPKMenuCommand(SPKL(@"MESSAGES_MESSAGING_PREVIEW_SIZE_LARGE"), nil, nil, @"msgs_chat_preview_size", @"large", NO)
    ]];
}

UIMenu *SPKLastActiveFormatMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"msgs_last_active_format", @"off", NO),
        SPKMenuCommand(SPKL(@"MENU_SMART"), nil, nil, @"msgs_last_active_format", @"smart", NO),
        SPKMenuCommand(SPKL(@"MENU_DATE_TIME"), nil, nil, @"msgs_last_active_format", @"datetime", NO)
    ]];
}

UIMenu *SPKLiquidGlassModeMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, kSPKPrefInterfaceLiquidGlassMode, @"follow", YES),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_ON"), nil, nil, kSPKPrefInterfaceLiquidGlassMode, @"on", YES),
                         SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, kSPKPrefInterfaceLiquidGlassMode, @"off", YES)
                     ]]
    ]];
}

UIMenu *SPKLiquidGlassTabBarStateMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, kSPKPrefInterfaceLiquidGlassTabBarMode, @"default", YES),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_FIXED"), nil, nil, kSPKPrefInterfaceLiquidGlassTabBarMode, @"fixed", YES),
                         SPKMenuCommand(SPKL(@"MENU_HIDE_SCROLL"), nil, nil, kSPKPrefInterfaceLiquidGlassTabBarMode, @"hide", YES)
                     ]]
    ]];
}

UIMenu *SPKScrollEdgeStyleMenu(void) {
    // Only Off needs a restart: Instagram's own edge effect hides happen once
    // while screens are set up. Every other style applies to open screens live.
    NSMutableArray<UIMenuElement *> *styles = [NSMutableArray arrayWithArray:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, kSPKPrefInterfaceScrollEdgeStyle, @"default", NO),
        SPKMenuCommand(SPKL(@"MENU_SOFT"), nil, nil, kSPKPrefInterfaceScrollEdgeStyle, @"soft", NO),
        SPKMenuCommand(SPKL(@"MENU_HARD"), nil, nil, kSPKPrefInterfaceScrollEdgeStyle, @"hard", NO)
    ]];
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, kSPKPrefInterfaceScrollEdgeStyle, @"off", YES),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:styles]
    ]];
}

UIMenu *SPKStoryManualSeenModeMenu(void) {
    static NSString *const kSPKStoryManualSeenModeKey = @"stories_manual_seen_mode";
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, kSPKStoryManualSeenModeKey, @"off", NO),
        SPKMenuCommand(SPKL(@"STORIES_SEEN_RECEIPTS_MANUAL_SEEN_MODE_TAP"), nil, nil, kSPKStoryManualSeenModeKey, @"tap", NO),
        SPKMenuCommand(SPKL(@"STORIES_SEEN_RECEIPTS_MANUAL_SEEN_MODE_TOGGLE"), nil, nil, kSPKStoryManualSeenModeKey, @"toggle", NO)
    ]];
}

UIMenu *SPKSwipeCloseCommentsDirectionMenu(void) {
    static NSString *const kSPKSwipeCloseCommentsDirectionKey = @"general_comments_swipe_close_direction";
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_BOTH"), @"left_right", nil, kSPKSwipeCloseCommentsDirectionKey, @"both", NO),
        SPKMenuCommand(SPKL(@"MENU_LEFT"), @"arrow_left", nil, kSPKSwipeCloseCommentsDirectionKey, @"left", NO),
        SPKMenuCommand(SPKL(@"MENU_RIGHT"), @"arrow_right", nil, kSPKSwipeCloseCommentsDirectionKey, @"right", NO)
    ]];
}

UIMenu *SPKSettingsNewBadgesMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_NEW_BADGES_UNTIL_SEEN"), nil, nil, @"tools_settings_new_badges", @"until_seen", NO),
        SPKMenuCommand(SPKL(@"MENU_NEW_BADGES_KEEP"), nil, nil, @"tools_settings_new_badges", @"keep", NO),
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"tools_settings_new_badges", @"off", NO)
    ]];
}

UIMenu *SPKCacheAutoClearMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_NEVER"), nil, nil, @"general_cache_auto_clear", @"never", NO),
        SPKMenuCommand(SPKL(@"MENU_ALWAYS"), nil, nil, @"general_cache_auto_clear", @"always", NO),
        SPKMenuCommand(SPKL(@"MENU_DAILY"), nil, nil, @"general_cache_auto_clear", @"daily", NO),
        SPKMenuCommand(SPKL(@"MENU_WEEKLY"), nil, nil, @"general_cache_auto_clear", @"weekly", NO),
        SPKMenuCommand(SPKL(@"MENU_MONTHLY"), nil, nil, @"general_cache_auto_clear", @"monthly", NO)
    ]];
}

UIMenu *SPKNotificationProgressSubtitleStyleMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_BOTH"), nil, nil, kSPKNotificationProgressSubtitleStyleKey, @"both", NO),
        SPKMenuCommand(SPKL(@"MENU_PERCENT"), nil, nil, kSPKNotificationProgressSubtitleStyleKey, @"percent", NO),
        SPKMenuCommand(SPKL(@"MENU_BYTES"), nil, nil, kSPKNotificationProgressSubtitleStyleKey, @"bytes", NO),
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, kSPKNotificationProgressSubtitleStyleKey, @"off", NO)
    ]];
}

UIMenu *SPKNotificationStyleMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_NOTIFICATION_STYLE_PILL"), nil, nil, kSPKNotificationStyleKey, @"pill", NO),
        SPKMenuCommand(SPKL(@"MENU_NOTIFICATION_STYLE_INSTAGRAM"), nil, nil, kSPKNotificationStyleKey, @"instagram", NO)
    ]];
}

UIMenu *SPKInstagramToastDesignMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"notifs_instagram_toast_design", @"default", YES),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_ON"), nil, nil, @"notifs_instagram_toast_design", @"on", YES),
                         SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, @"notifs_instagram_toast_design", @"off", YES)
                     ]]
    ]];
}

UIMenu *SPKNotificationModeMenu(NSString *defaultsKey) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_NOTIFICATION_MODE_ALL"), nil, nil, defaultsKey, kSPKNotificationModeValueAll, NO),
        SPKMenuCommand(SPKL(@"MENU_NOTIFICATION_MODE_BANNER"), nil, nil, defaultsKey, kSPKNotificationModeValueBanner, NO),
        SPKMenuCommand(SPKL(@"MENU_NOTIFICATION_MODE_HAPTIC"), nil, nil, defaultsKey, kSPKNotificationModeValueHaptic, NO),
        SPKMenuCommand(SPKL(@"MENU_OFF"), nil, nil, defaultsKey, kSPKNotificationModeValueOff, NO)
    ]];
}

UIMenu *SPKNotificationPillPositionMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_TOP"), nil, nil, kSPKNotificationPillPositionKey, @"top", NO),
        SPKMenuCommand(SPKL(@"MENU_BOTTOM"), nil, nil, kSPKNotificationPillPositionKey, @"bottom", NO)
    ]];
}

UIMenu *SPKMediaVideoQualityMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, @"downloads_video_quality", @"high_ignore_dash", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_ALWAYS_ASK"), nil, nil, @"downloads_video_quality", @"always_ask", NO),
                         SPKMenuCommand(SPKL(@"MENU_HIGH"), nil, nil, @"downloads_video_quality", @"high", NO),
                         SPKMenuCommand(SPKL(@"MENU_MEDIUM"), nil, nil, @"downloads_video_quality", @"medium", NO),
                         SPKMenuCommand(SPKL(@"MENU_LOW"), nil, nil, @"downloads_video_quality", @"low", NO)
                     ]]
    ]];
}

UIMenu *SPKMediaPhotoQualityMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_ALWAYS_ASK"), nil, nil, @"downloads_photo_quality", @"always_ask", NO),
        SPKMenuCommand(SPKL(@"MENU_MAX"), nil, nil, @"downloads_photo_quality", @"max", NO),
        SPKMenuCommand(SPKL(@"MENU_HIGH"), nil, nil, @"downloads_photo_quality", @"high", NO),
        SPKMenuCommand(SPKL(@"MENU_MEDIUM"), nil, nil, @"downloads_photo_quality", @"medium", NO),
        SPKMenuCommand(SPKL(@"MENU_LOW"), nil, nil, @"downloads_photo_quality", @"low", NO)
    ]];
}

// Auto-save mirrors the download quality menus minus "Always Ask": there's no user
// present to answer a picker mid-story. "Default" (ignore DASH) is the auto-save
// default -- it takes the ready-to-play file instead of running an FFmpeg merge for
// every story you happen to watch.
UIMenu *SPKAutoSaveDestinationMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_SPARKLE_GALLERY"), nil, nil, kSPKAutoSaveDestinationKey, @"gallery", NO),
        SPKMenuCommand(SPKL(@"MENU_PHOTOS_APP"), nil, nil, kSPKAutoSaveDestinationKey, @"photos", NO)
    ]];
}

UIMenu *SPKAutoSaveVideoQualityMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_DEFAULT"), nil, nil, kSPKAutoSaveVideoQualityKey, @"high_ignore_dash", NO),
        [UIMenu menuWithTitle:@""
                        image:nil
                   identifier:nil
                      options:UIMenuOptionsDisplayInline
                     children:@[
                         SPKMenuCommand(SPKL(@"MENU_HIGH"), nil, nil, kSPKAutoSaveVideoQualityKey, @"high", NO),
                         SPKMenuCommand(SPKL(@"MENU_MEDIUM"), nil, nil, kSPKAutoSaveVideoQualityKey, @"medium", NO),
                         SPKMenuCommand(SPKL(@"MENU_LOW"), nil, nil, kSPKAutoSaveVideoQualityKey, @"low", NO)
                     ]]
    ]];
}

UIMenu *SPKAutoSavePhotoQualityMenu(void) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKL(@"MENU_HIGH"), nil, nil, kSPKAutoSavePhotoQualityKey, @"high", NO),
        SPKMenuCommand(SPKL(@"MENU_LOW"), nil, nil, kSPKAutoSavePhotoQualityKey, @"low", NO)
    ]];
}

// Every auto-save surface offers the same All/Selected choice over its own pref; only
// the subject differs (users for stories/instants, chats for DMs).
UIMenu *SPKAutoSaveFilterModeMenu(NSString *filterModeKey, SPKAutoSaveFilterSubject subject) {
    return [UIMenu menuWithChildren:@[
        SPKMenuCommand(SPKAutoSaveFilterModeTitle(subject, YES), nil, nil, filterModeKey, @"all", NO),
        SPKMenuCommand(SPKAutoSaveFilterModeTitle(subject, NO), nil, nil, filterModeKey, @"selected", NO)
    ]];
}

UIMenu *SPKStoryAutoSaveFilterModeMenu(void) {
    return SPKAutoSaveFilterModeMenu(@"stories_auto_save_filter_mode", SPKAutoSaveFilterSubjectUsers);
}

SPKSetting *SPKFeedHeaderButtonDefaultActionNavigationSetting(void) {
    // A navigation row (like the media action button's Default Tap Action) rather
    // than a menu-button cell: the selected value renders as a full-width subtitle
    // beneath the title instead of squeezing / truncating the title on one line.
    SPKSetting *setting = [SPKSetting navigationCellWithTitle:SPKL(@"SPKTOPICSETTINGSSUPPORT_GENERAL_DEFAULT_TAP_ACTION_TITLE")
                                                     subtitle:@""
                                                         icon:SPKSettingsIcon(@"action")
                                               viewController:[SPKHeaderButtonDefaultActionPickerViewController new]];
    setting.accessoryTextProvider = ^NSString * {
        return SPKHeaderButtonDefaultActionTitle();
    };
    setting.iconProvider = ^UIImage * {
        return SPKSettingsIcon(SPKHeaderButtonDefaultActionIconName());
    };
    return setting;
}

