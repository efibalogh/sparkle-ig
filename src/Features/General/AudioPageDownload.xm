#import "SPKStrings.h"
#import <objc/message.h>
#import <malloc/malloc.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "../../AssetUtils.h"
#import "../../Shared/ActionButton/ActionButtonCore.h"
#import "../../Shared/Audio/SPKAudioDownloadCoordinator.h"
#import "../../Shared/Audio/SPKAudioItem.h"
#import "../../Shared/Gallery/SPKGallerySaveMetadata.h"
#import "../../Shared/MediaDownload/SPKDashParser.h"
#import "../../Shared/UI/SPKChrome.h"
#import "../../Shared/UI/SPKChromeGlassMirror.h"
#import "../../Shared/UI/SPKNotificationCenter.h"
#import "../../Utils.h"
#import "../../App/SPKPerfMeter.h"

static NSInteger const kSPKAudioPageDownloadButtonTag = 1351;
static const void *kSPKAudioPageButtonKey = &kSPKAudioPageButtonKey;
static NSString *const kSPKAudioPageDefaultActionKey = @"downloads_audio_page_default_action";
static NSString *const kSPKAudioPageActionFiles = @"files";
static NSString *const kSPKAudioPageActionShare = @"share";
static NSString *const kSPKAudioPageActionConvertShare = @"convert_share";
static NSString *const kSPKAudioPageActionGallery = @"gallery";
static NSString *const kSPKAudioPageActionConvertGallery = @"convert_gallery";
static NSString *const kSPKAudioPageActionPlay = @"play";
static NSString *const kSPKAudioPageActionCopyURL = @"copy_url";

static id SPKAudioPageReadIvar(id object, const char *name) {
    if (!object || !name)
        return nil;
    for (Class cls = [object class]; cls && cls != NSObject.class; cls = class_getSuperclass(cls)) {
        Ivar ivar = class_getInstanceVariable(cls, name);
        if (ivar)
            return object_getIvar(object, ivar);
    }
    return nil;
}

static NSString *SPKAudioPageString(id value) {
    if ([value isKindOfClass:NSString.class])
        return [(NSString *)value length] > 0 ? value : nil;
    if ([value respondsToSelector:@selector(stringValue)])
        return [value stringValue];
    return nil;
}

static id SPKAudioPageCall(id object, NSString *selectorName) {
    SEL selector = NSSelectorFromString(selectorName);
    if (!object || ![object respondsToSelector:selector])
        return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

static NSURL *SPKAudioPageURL(id object, NSArray<NSString *> *names) {
    for (NSString *name in names) {
        id value = SPKAudioPageCall(object, name);
        if (!value) {
            @try {
                value = [object valueForKey:name];
            } @catch (__unused NSException *exception) {
            }
        }
        if ([value isKindOfClass:NSURL.class])
            return value;
        NSString *string = SPKAudioPageString(value);
        if (string.length > 0) {
            NSURL *url = [NSURL URLWithString:string];
            if (url)
                return url;
        }
    }
    return nil;
}

static NSURL *SPKAudioPageResolveAudioURL(id asset) {
    NSURL *url = SPKAudioPageURL(asset, @[ @"audioFileUrl", @"audioFileURL", @"progressiveDownloadURL", @"playableAudioURL", @"audioURL" ]);
    if (url)
        return url;
    NSData *manifestData = SPKAudioPageReadIvar(asset, "_dashManifestData");
    if ([manifestData isKindOfClass:NSData.class] && manifestData.length > 0) {
        NSString *xml = [[NSString alloc] initWithData:manifestData encoding:NSUTF8StringEncoding];
        NSArray<SPKDashRepresentation *> *reps = [SPKDashParser parseManifest:xml ?: @""];
        SPKDashRepresentation *best = nil;
        for (SPKDashRepresentation *rep in reps) {
            if (![rep.contentType.lowercaseString containsString:@"audio"])
                continue;
            if (!best || rep.bandwidth > best.bandwidth)
                best = rep;
        }
        return best.url;
    }
    return nil;
}

static NSString *SPKAudioPageStringForAsset(id asset, NSArray<NSString *> *names) {
    for (NSString *name in names) {
        NSString *string = SPKAudioPageString(SPKAudioPageCall(asset, name));
        if (string.length > 0)
            return string;
        @try {
            string = SPKAudioPageString([asset valueForKey:name]);
            if (string.length > 0)
                return string;
        } @catch (__unused NSException *exception) {
        }
    }
    return nil;
}

// Instagram 457 and later show a rebuilt Swift audio page; 410 keeps the original.
static Class SPKAudioPageV2ControllerClass(void) {
    return SPKCachedClass("_TtC13IGAudioPageV227IGAudioPageV2ViewController");
}

static UIViewController *SPKAudioPageControllerForView(UIView *view) {
    Class legacy = SPKCachedClass("IGAudioPageViewController");
    Class rebuilt = SPKAudioPageV2ControllerClass();
    if (!legacy && !rebuilt)
        return nil;
    UIResponder *responder = view;
    while (responder) {
        if ((legacy && [responder isKindOfClass:legacy]) || (rebuilt && [responder isKindOfClass:rebuilt]))
            return (UIViewController *)responder;
        responder = responder.nextResponder;
    }
    return nil;
}

// The rebuilt page keeps its loaded audio in a Swift state struct whose first field
// is an enum holding the asset object (music or original audio). Swift may keep the
// case tag in the pointer's spare bits, so each candidate is checked to be the start
// of a heap block whose class is one of the two asset classes before it is used.
static id SPKAudioPageV2AssetFromState(UIViewController *controller) {
    id components = SPKAudioPageReadIvar(controller, "components");
    id data = SPKAudioPageReadIvar(components, "data");
    if (!data)
        return nil;
    Ivar stateIvar = NULL;
    for (Class cls = object_getClass(data); cls && !stateIvar; cls = class_getSuperclass(cls))
        stateIvar = class_getInstanceVariable(cls, "state");
    if (!stateIvar)
        return nil;
    Class music = SPKCachedClass("IGSundialMusicAsset");
    Class original = SPKCachedClass("IGSundialOriginalAudioAsset");
    if (!music && !original)
        return nil;
    uintptr_t raw = *(uintptr_t *)((uint8_t *)(__bridge void *)data + ivar_getOffset(stateIvar));
    const uintptr_t masks[] = {~(uintptr_t)0, 0x0FFFFFFFFFFFFFF8ULL, 0x00FFFFFFFFFFFFF8ULL};
    for (size_t i = 0; i < sizeof(masks) / sizeof(masks[0]); i++) {
        uintptr_t candidate = raw & masks[i];
        if (candidate < 0x100000000ULL || (candidate & 0x7) != 0)
            continue;
        if (!malloc_zone_from_ptr((const void *)candidate) || malloc_size((const void *)candidate) == 0)
            continue;
        Class cls = object_getClass((__bridge id)(void *)candidate);
        if ((music && cls == music) || (original && cls == original))
            return (__bridge id)(void *)candidate;
    }
    return nil;
}

static id SPKAudioPageAssetForController(UIViewController *controller) {
    if (!controller)
        return nil;
    Class rebuilt = SPKAudioPageV2ControllerClass();
    if (rebuilt && [controller isKindOfClass:rebuilt]) {
        // Pages opened from a reel carry the asset in their intent target; pages
        // opened from a link carry only the audio ID and load the asset later.
        id target = SPKAudioPageReadIvar(controller, "intentTarget");
        id asset = SPKAudioPageCall(target, @"audioAsset");
        if (!asset) {
            asset = SPKAudioPageV2AssetFromState(controller);
            SPKLog(@"AudioPage", @"intent target had no asset, state lookup %@", asset ? NSStringFromClass([asset class]) : @"failed");
        }
        return asset;
    }
    return SPKAudioPageReadIvar(controller, "_audioAsset") ?: SPKAudioPageReadIvar(controller, "_music") ?: SPKAudioPageReadIvar(controller, "_originalAudio");
}

static SPKAudioItem *SPKAudioPageItem(NSURL *url, SPKGallerySaveMetadata *metadata) {
    SPKAudioItem *item = [SPKAudioItem itemWithURL:url source:SPKAudioSourceAudioPage];
    item.artist = metadata.sourceUsername;
    item.title = metadata.customName;
    item.mediaIdentifier = metadata.sourceMediaPK;
    item.sourceURLString = url.absoluteString;
    return item;
}

static void SPKAudioPageRunAction(NSString *action, NSURL *url, UIView *sourceView, SPKGallerySaveMetadata *metadata) {
    if (![SPKUtils getBoolPref:@"downloads_audio_enabled"] && ![action isEqualToString:kSPKAudioPageActionPlay]) {
        SPKNotify(kSPKNotificationDownloadShare, SPKL(@"GENERAL_AUDIO_PAGE_DOWNLOAD_AUDIO_DOWNLOADS_DISABLED_TEXT"), nil, @"error_filled", SPKNotificationToneError);
        return;
    }
    SPKAudioItem *item = SPKAudioPageItem(url, metadata);
    UIViewController *presenter = SPKAudioPageControllerForView(sourceView) ?: topMostController();
    if ([action isEqualToString:kSPKAudioPageActionFiles]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionSaveToFiles item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationDownloadAudio];
    } else if ([action isEqualToString:kSPKAudioPageActionGallery]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionConvertAndSaveToGallery item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationDownloadAudioGallery];
    } else if ([action isEqualToString:kSPKAudioPageActionConvertGallery]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionConvertAndSaveToGallery item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationDownloadAudioGallery];
    } else if ([action isEqualToString:kSPKAudioPageActionPlay]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionPlay item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationPlayAudio];
    } else if ([action isEqualToString:kSPKAudioPageActionCopyURL]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionCopyURL item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationCopyAudioURL];
    } else if ([action isEqualToString:kSPKAudioPageActionConvertShare]) {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionConvertAndShare item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationDownloadAudioShare];
    } else {
        [SPKAudioDownloadCoordinator performAction:SPKAudioActionConvertAndShare item:item presenter:presenter sourceView:sourceView metadata:metadata notificationIdentifier:kSPKNotificationDownloadAudioShare];
    }
}

static NSString *SPKAudioPageIconForAction(NSString *action) {
    if ([action isEqualToString:kSPKAudioPageActionFiles])
        return @"audio_download";
    if ([action isEqualToString:kSPKAudioPageActionGallery])
        return @"sparkle_gallery";
    if ([action isEqualToString:kSPKAudioPageActionConvertGallery])
        return @"sparkle_gallery";
    if ([action isEqualToString:kSPKAudioPageActionShare] || [action isEqualToString:kSPKAudioPageActionConvertShare])
        return @"share";
    if ([action isEqualToString:kSPKAudioPageActionPlay])
        return @"play";
    if ([action isEqualToString:kSPKAudioPageActionCopyURL])
        return @"link";
    return @"action";
}

static UIImage *SPKAudioPageMenuIcon(NSString *iconName) {
    return [[[SPKAssetUtils menuIconNamed:iconName] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] imageWithTintColor:[UIColor labelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
}

static UIImage *SPKAudioPageActionIcon(NSString *identifier, NSString *fallbackIconName) {
    UIImage *actionButtonIcon = SPKActionButtonMenuIconForIdentifier(identifier, 22.0);
    if (actionButtonIcon)
        return actionButtonIcon;
    return SPKAudioPageMenuIcon(fallbackIconName);
}

static NSDictionary *SPKAudioPageResolvedPayload(UIView *sourceView) {
    UIViewController *vc = SPKAudioPageControllerForView(sourceView);
    id asset = SPKAudioPageAssetForController(vc);
    NSURL *url = SPKAudioPageResolveAudioURL(asset);
    if (!url) {
        SPKNotify(kSPKNotificationDownloadShare, SPKL(@"GENERAL_AUDIO_PAGE_DOWNLOAD_COULD_NOT_FIND_AUDIO_URL_TEXT"), nil, @"error_filled", SPKNotificationToneError);
        return nil;
    }

    SPKGallerySaveMetadata *metadata = [[SPKGallerySaveMetadata alloc] init];
    metadata.source = (int16_t)SPKGallerySourceAudioPage;
    // `artist` is the owning account (an IGUser on 410, a user fragment on newer
    // builds); `artistDisplayName` is a display name ("Taylor Swift") for songs,
    // which is not a username and must not become one.
    id artist = SPKAudioPageCall(asset, @"artist");
    NSString *username = [SPKUtils sanitizedInstagramUsername:SPKAudioPageStringForAsset(artist, @[ @"username" ])];
    if (username.length > 0) {
        metadata.sourceUsername = username;
        metadata.sourceUserPK = SPKAudioPageStringForAsset(artist, @[ @"pk" ]);
    } else {
        NSString *rawArtist = SPKAudioPageStringForAsset(asset, @[ @"artistDisplayName", @"username", @"displayArtist" ]);
        metadata.sourceUsername = [SPKUtils sanitizedInstagramUsername:rawArtist];
        // A name that is not a handle still names the file; it is never used as
        // profile attribution.
        if (metadata.sourceUsername.length == 0 && rawArtist.length > 0)
            metadata.importFileNameStem = rawArtist;
    }
    metadata.customName = SPKAudioPageStringForAsset(asset, @[ @"title", @"originalAudioTitle" ]);
    metadata.sourceMediaPK = SPKAudioPageStringForAsset(asset, @[ @"audioAssetId", @"pk", @"id" ]);
    return @{@"url" : url, @"metadata" : metadata};
}

static UIAction *SPKAudioPageMenuAction(NSString *title, NSString *action, NSString *iconIdentifier, NSString *fallbackIconName, UIView *sourceView) {
    return [UIAction actionWithTitle:title
                               image:SPKAudioPageActionIcon(iconIdentifier, fallbackIconName)
                          identifier:nil
                             handler:^(__unused UIAction *menuAction) {
                                 NSDictionary *payload = SPKAudioPageResolvedPayload(sourceView);
                                 NSURL *url = payload[@"url"];
                                 SPKGallerySaveMetadata *metadata = payload[@"metadata"];
                                 if (!url || !metadata)
                                     return;
                                 SPKAudioPageRunAction(action, url, sourceView, metadata);
                             }];
}

static UIMenu *SPKAudioPageMenuForButton(UIButton *button) {
    return [UIMenu menuWithTitle:@""
                           image:nil
                      identifier:nil
                         options:0
                        children:@[
                            SPKAudioPageMenuAction(SPKL(@"ALERT_ACTION_SAVE_AUDIO_FILES"), kSPKAudioPageActionFiles, kSPKActionDownloadAudio, @"audio_download", button),
                            SPKAudioPageMenuAction(SPKL(@"ALERT_ACTION_SHARE_AUDIO"), kSPKAudioPageActionShare, kSPKActionDownloadAudioShare, @"share", button),
                            SPKAudioPageMenuAction(SPKL(@"ALERT_ACTION_SAVE_AUDIO_GALLERY"), kSPKAudioPageActionGallery, kSPKActionDownloadAudioGallery, @"sparkle_gallery", button),
                            SPKAudioPageMenuAction(SPKL(@"ALERT_ACTION_PLAY_AUDIO"), kSPKAudioPageActionPlay, kSPKActionPlayAudio, @"play", button),
                            SPKAudioPageMenuAction(SPKL(@"ALERT_ACTION_COPY_AUDIO_DOWNLOAD_URL"), kSPKAudioPageActionCopyURL, kSPKActionCopyAudioURL, @"link", button)
                        ]];
}

static void SPKAudioPageRunDefaultAction(UIView *sourceView) {
    NSString *action = [SPKUtils getStringPref:kSPKAudioPageDefaultActionKey];
    if (action.length == 0)
        action = kSPKAudioPageActionShare;

    NSDictionary *payload = SPKAudioPageResolvedPayload(sourceView);
    NSURL *url = payload[@"url"];
    SPKGallerySaveMetadata *metadata = payload[@"metadata"];
    if (!url || !metadata)
        return;
    SPKAudioPageRunAction(action, url, sourceView, metadata);
}

static UIView *SPKAudioPageButtonAnchor(UIView *bar) {
    UIView *share = SPKAudioPageReadIvar(bar, "shareButton");
    UIView *save = SPKAudioPageReadIvar(bar, "saveButton");
    BOOL shareValid = share && !share.hidden && !CGRectIsEmpty(share.frame);
    BOOL saveValid = save && !save.hidden && !CGRectIsEmpty(save.frame);
    if (shareValid && saveValid) {
        return CGRectGetMinX(save.frame) <= CGRectGetMinX(share.frame) ? save : share;
    }
    return saveValid ? save : (shareValid ? share : nil);
}

static UIColor *SPKAudioPageBackgroundColorFromAnchor(UIView *anchor) {
    UIColor *color = anchor.backgroundColor;
    if (color && CGColorGetAlpha(color.CGColor) > 0.01)
        return color;
    if (anchor.layer.backgroundColor && CGColorGetAlpha(anchor.layer.backgroundColor) > 0.01) {
        return [UIColor colorWithCGColor:anchor.layer.backgroundColor];
    }
    return [SPKUtils SPKColor_InstagramSecondaryBackground];
}

static void SPKAudioPagePinEdges(UIView *view, UIView *host) {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [view.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
        [view.trailingAnchor constraintEqualToAnchor:host.trailingAnchor],
        [view.topAnchor constraintEqualToAnchor:host.topAnchor],
        [view.bottomAnchor constraintEqualToAnchor:host.bottomAnchor]
    ]];
}

static UIButton *SPKAudioPageButtonForHost(UIView *host) {
    return objc_getAssociatedObject(host, kSPKAudioPageButtonKey);
}

static void SPKAudioPageInstallButton(UIView *bar) {
    // Master audio-downloads toggle also gates the audio-page button entirely.
    if (![SPKUtils getBoolPref:@"downloads_audio_enabled"] ||
        ![SPKUtils getBoolPref:@"downloads_audio_page_button"]) {
        [[bar viewWithTag:kSPKAudioPageDownloadButtonTag] removeFromSuperview];
        return;
    }
    UIView *anchor = SPKAudioPageButtonAnchor(bar);
    UIView *host = [bar viewWithTag:kSPKAudioPageDownloadButtonTag];
    UIButton *button = [host isKindOfClass:UIView.class] ? SPKAudioPageButtonForHost(host) : nil;
    if (![button isKindOfClass:UIButton.class] || [button isKindOfClass:SPKChromeButton.class]) {
        if (host)
            [host removeFromSuperview];
        host = [UIView new];
        host.tag = kSPKAudioPageDownloadButtonTag;
        host.translatesAutoresizingMaskIntoConstraints = YES;
        host.clipsToBounds = NO;

        SPKChromeCanvas *canvas = [SPKChromeCanvas new];
        canvas.userInteractionEnabled = YES;
        [host addSubview:canvas];
        SPKAudioPagePinEdges(canvas, host);

        // Keep a native UIButton as the menu source so iOS 26 can morph the
        // button image with the menu, but put it inside SPKChromeCanvas so
        // Hide UI on Capture redacts it instead of removing it from screen.
        button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.showsMenuAsPrimaryAction = NO;
        button.adjustsImageWhenHighlighted = YES;
        [button addTarget:bar action:@selector(spk_audioPageDownloadTapped:) forControlEvents:UIControlEventTouchUpInside];
        [canvas.contentContainer addSubview:button];
        SPKAudioPagePinEdges(button, canvas.contentContainer);
        objc_setAssociatedObject(host, kSPKAudioPageButtonKey, button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [bar addSubview:host];
    }
    if (!anchor) {
        if (CGRectIsEmpty(host.frame)) {
            host.hidden = YES;
        }
        return;
    }

    NSString *defaultAction = [SPKUtils getStringPref:kSPKAudioPageDefaultActionKey];
    if (defaultAction.length == 0)
        defaultAction = kSPKAudioPageActionShare;

    CGFloat side = MAX(28.0, CGRectGetHeight(anchor.frame));

    UIImage *icon = [SPKAssetUtils instagramIconNamed:SPKAudioPageIconForAction(defaultAction)
                                            pointSize:24.0
                                        renderingMode:UIImageRenderingModeAlwaysTemplate];
    [button setImage:icon forState:UIControlStateNormal];
    button.tintColor = UIColor.labelColor;
    button.backgroundColor = SPKAudioPageBackgroundColorFromAnchor(anchor);
    button.layer.cornerRadius = side / 2.0;
    button.clipsToBounds = YES;
    if (!button.menu) {
        button.menu = SPKAudioPageMenuForButton(button);
    }
    BOOL isNone = [defaultAction isEqualToString:@"none"];
    button.showsMenuAsPrimaryAction = isNone;

    host.frame = CGRectMake(CGRectGetMinX(anchor.frame) - side - 8.0, CGRectGetMidY(anchor.frame) - side / 2.0, side, side);
    button.hidden = NO;
    host.hidden = NO;
    [bar bringSubviewToFront:host];
}

#pragma mark - Rebuilt audio page (Instagram 457+)

// The rebuilt page has no action bar. Its only chrome that stays on screen is the
// top row: a back button on one side and a glass group (bookmark and more) on the
// other. The button sits beside that group as its own glass circle, clear of the
// header's variable content. Once the header scrolls away the group shrinks to the
// bookmark alone in the collapsed bar; the button fades out with the full group
// there, like the old page's header button, so the bar's title keeps its width.
//
// With Hide UI on Capture off it is the system glass button, which reacts to
// touches and morphs into its menu like Instagram's own glass buttons. With it on,
// it is built like the profile action button: a chrome button whose glass circle
// lives inside its capture canvas, so recordings drop the whole button, and whose
// layer radius shapes the menu's highlight and dismissal previews.

static const void *kSPKAudioPageV2HostKey = &kSPKAudioPageV2HostKey;
static const void *kSPKAudioPageV2GlassKey = &kSPKAudioPageV2GlassKey;
static const void *kSPKAudioPageV2ActionKey = &kSPKAudioPageV2ActionKey;
static const void *kSPKAudioPageV2ModeKey = &kSPKAudioPageV2ModeKey;
static CGFloat const kSPKAudioPageV2Gap = 8.0;
static CGFloat const kSPKAudioPageV2IconPointSize = 24.0;

static CGFloat SPKAudioPageV2EffectiveAlpha(UIView *view, UIView *stop) {
    CGFloat alpha = 1.0;
    for (UIView *current = view; current; current = current.superview) {
        if (current.hidden)
            return 0.0;
        alpha *= current.alpha;
        if (current == stop)
            break;
    }
    return alpha;
}

// The full header group (bookmark and more). The compact group replaces it in the
// collapsed bar; the two cross-fade as the header scrolls.
static UIView *SPKAudioPageV2ExpandedGroup(UIView *topActions, CGFloat *alphaOut) {
    UIView *group = SPKAudioPageReadIvar(topActions, "expandedGroup");
    if (![group isKindOfClass:UIView.class] || CGRectIsEmpty(group.bounds)) {
        if (alphaOut)
            *alphaOut = 0.0;
        return nil;
    }
    if (alphaOut)
        *alphaOut = SPKAudioPageV2EffectiveAlpha(group, topActions);
    return group;
}

// The system glass button only records when its menu is presenting or closing, so
// layout leaves it alone meanwhile; UIKit draws and morphs everything else.
@interface SPKAudioPageGlassButton : UIButton
@property (nonatomic, assign) CFTimeInterval spk_menuHoldUntil;
@end

@implementation SPKAudioPageGlassButton

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
    willDisplayMenuForConfiguration:(UIContextMenuConfiguration *)configuration
                           animator:(id<UIContextMenuInteractionAnimating>)animator {
    [super contextMenuInteraction:interaction willDisplayMenuForConfiguration:configuration animator:animator];
    self.spk_menuHoldUntil = CACurrentMediaTime() + 30.0;
    if (![SPKUtils getBoolPref:@"general_disable_haptics"])
        [[UISelectionFeedbackGenerator new] selectionChanged];
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
       willEndForConfiguration:(UIContextMenuConfiguration *)configuration
                      animator:(id<UIContextMenuInteractionAnimating>)animator {
    [super contextMenuInteraction:interaction willEndForConfiguration:configuration animator:animator];
    self.spk_menuHoldUntil = CACurrentMediaTime() + 2.5;
    __weak SPKAudioPageGlassButton *weakSelf = self;
    [animator addCompletion:^{
        weakSelf.spk_menuHoldUntil = 0.0;
    }];
}

@end

static BOOL SPKAudioPageV2MenuIsTransitioning(UIButton *button) {
    if ([button isKindOfClass:SPKAudioPageGlassButton.class])
        return CACurrentMediaTime() < ((SPKAudioPageGlassButton *)button).spk_menuHoldUntil;
    return button && SPKActionButtonMenuIsTransitioning(button);
}

static UIButtonConfiguration *SPKAudioPageV2GlassConfiguration(void) {
    if (!NSClassFromString(@"UIGlassEffect"))
        return nil;
    SEL selector = NSSelectorFromString(@"glassButtonConfiguration");
    if (![UIButtonConfiguration respondsToSelector:selector])
        return nil;
    id configuration = ((id (*)(id, SEL))objc_msgSend)(UIButtonConfiguration.class, selector);
    return [configuration isKindOfClass:UIButtonConfiguration.class] ? configuration : nil;
}

static UIButton *SPKAudioPageV2BuildGlassButton(void) {
    UIButtonConfiguration *configuration = SPKAudioPageV2GlassConfiguration();
    if (!configuration)
        return nil;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    configuration.contentInsets = NSDirectionalEdgeInsetsZero;
    configuration.baseForegroundColor = UIColor.labelColor;
    SPKAudioPageGlassButton *button = [SPKAudioPageGlassButton buttonWithType:UIButtonTypeSystem];
    button.configuration = configuration;
    button.tag = kSPKAudioPageDownloadButtonTag;
    button.accessibilityIdentifier = @"sparkle-audio-page-button";
    button.translatesAutoresizingMaskIntoConstraints = YES;
    button.showsMenuAsPrimaryAction = NO;
    [button addTarget:button action:@selector(spk_audioPageDownloadTapped:) forControlEvents:UIControlEventTouchUpInside];
    return button;
}

// The button follows the full header group's appearance changes as Instagram makes
// them, copied inside the same setter call. Instagram swaps the full and compact
// groups by flipping `hidden` with no animation of its own, so the button flips
// `hidden` too rather than fading: its glass then appears and leaves exactly the
// way the group's does. Alpha and transform are copied the same way in case a
// later build animates them.
@interface SPKAudioPageGroupLink : NSObject
@property (nonatomic, weak) UIButton *button;
@end

@implementation SPKAudioPageGroupLink
@end

static const void *kSPKAudioPageV2GroupLinkKey = &kSPKAudioPageV2GroupLinkKey;

static UIButton *SPKAudioPageV2LinkedButton(UIView *group) {
    SPKAudioPageGroupLink *link = objc_getAssociatedObject(group, kSPKAudioPageV2GroupLinkKey);
    return link.button;
}

static void SPKAudioPageV2MirrorGroup(UIView *group) {
    UIButton *button = SPKAudioPageV2LinkedButton(group);
    if (!button || SPKAudioPageV2MenuIsTransitioning(button))
        return;
    if (button.hidden != group.hidden)
        button.hidden = group.hidden;
    if (button.alpha != group.alpha)
        button.alpha = group.alpha;
    if (!CGAffineTransformEqualToTransform(button.transform, group.transform))
        button.transform = group.transform;
}

static void (*orig_groupSetAlpha)(UIView *, SEL, CGFloat);
static void SPKAudioPageV2GroupSetAlpha(UIView *self, SEL _cmd, CGFloat alpha) {
    orig_groupSetAlpha(self, _cmd, alpha);
    SPKAudioPageV2MirrorGroup(self);
}

static void (*orig_groupSetHidden)(UIView *, SEL, BOOL);
static void SPKAudioPageV2GroupSetHidden(UIView *self, SEL _cmd, BOOL hidden) {
    orig_groupSetHidden(self, _cmd, hidden);
    SPKAudioPageV2MirrorGroup(self);
}

static void (*orig_groupSetTransform)(UIView *, SEL, CGAffineTransform);
static void SPKAudioPageV2GroupSetTransform(UIView *self, SEL _cmd, CGAffineTransform transform) {
    orig_groupSetTransform(self, _cmd, transform);
    SPKAudioPageV2MirrorGroup(self);
}

static void SPKAudioPageV2InstallGroupMirror(void) {
    Class groupClass = objc_getClass("_TtC15IGDSGlassButton24IGDSGlassButtonGroupView");
    if (!groupClass)
        return;
    MSHookMessageEx(groupClass, @selector(setAlpha:), (IMP)SPKAudioPageV2GroupSetAlpha, (IMP *)&orig_groupSetAlpha);
    MSHookMessageEx(groupClass, @selector(setHidden:), (IMP)SPKAudioPageV2GroupSetHidden, (IMP *)&orig_groupSetHidden);
    MSHookMessageEx(groupClass, @selector(setTransform:), (IMP)SPKAudioPageV2GroupSetTransform, (IMP *)&orig_groupSetTransform);
}

static SPKActionMenuButton *SPKAudioPageV2BuildButton(CGFloat side) {
    SPKActionMenuButton *button = [[SPKActionMenuButton alloc] initWithSymbol:@""
                                                                     pointSize:kSPKAudioPageV2IconPointSize
                                                                      diameter:side];
    button.tag = kSPKAudioPageDownloadButtonTag;
    button.accessibilityIdentifier = @"sparkle-audio-page-button";
    button.translatesAutoresizingMaskIntoConstraints = YES;
    button.iconTint = UIColor.labelColor;
    button.tintColor = UIColor.labelColor;
    button.showsMenuAsPrimaryAction = NO;
    [button addTarget:button action:@selector(spk_audioPageDownloadTapped:) forControlEvents:UIControlEventTouchUpInside];

    UIView *glass = SPKChromeGlassMirrorMakeBubble(@"sparkle-audio-page-glass");
    if (glass) {
        button.bubbleColor = UIColor.clearColor;
        objc_setAssociatedObject(button, kSPKAudioPageV2GlassKey, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else {
        // Pre-iOS 26: a solid circle, like the old page's button.
        button.bubbleColor = [SPKUtils SPKColor_InstagramSecondaryBackground];
    }
    return button;
}

static void SPKAudioPageV2RemoveButton(UIViewController *controller) {
    UIView *button = objc_getAssociatedObject(controller, kSPKAudioPageV2HostKey);
    [button removeFromSuperview];
    objc_setAssociatedObject(controller, kSPKAudioPageV2HostKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// The same glyph the menu shows for that action, so the button tells you what a tap
// does. "None" shows the shared open-menu glyph.
static UIImage *SPKAudioPageV2IconForAction(NSString *action) {
    NSString *identifier = nil;
    if ([action isEqualToString:kSPKAudioPageActionFiles])
        identifier = kSPKActionDownloadAudio;
    else if ([action isEqualToString:kSPKAudioPageActionShare] || [action isEqualToString:kSPKAudioPageActionConvertShare])
        identifier = kSPKActionDownloadAudioShare;
    else if ([action isEqualToString:kSPKAudioPageActionGallery] || [action isEqualToString:kSPKAudioPageActionConvertGallery])
        identifier = kSPKActionDownloadAudioGallery;
    else if ([action isEqualToString:kSPKAudioPageActionPlay])
        identifier = kSPKActionPlayAudio;
    else if ([action isEqualToString:kSPKAudioPageActionCopyURL])
        identifier = kSPKActionCopyAudioURL;
    UIImage *icon = identifier ? SPKActionButtonMenuIconForIdentifier(identifier, kSPKAudioPageV2IconPointSize) : nil;
    if (!icon)
        icon = [SPKAssetUtils instagramIconNamed:SPKActionButtonOpenMenuIconName() pointSize:kSPKAudioPageV2IconPointSize];
    return [icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

static void SPKAudioPageV2RefreshAction(UIButton *button) {
    NSString *defaultAction = [SPKUtils getStringPref:kSPKAudioPageDefaultActionKey];
    if (defaultAction.length == 0)
        defaultAction = kSPKAudioPageActionShare;
    if ([objc_getAssociatedObject(button, kSPKAudioPageV2ActionKey) isEqualToString:defaultAction])
        return;
    objc_setAssociatedObject(button, kSPKAudioPageV2ActionKey, defaultAction, OBJC_ASSOCIATION_COPY_NONATOMIC);
    UIImage *icon = SPKAudioPageV2IconForAction(defaultAction);
    if ([button isKindOfClass:SPKChromeButton.class]) {
        ((SPKChromeButton *)button).iconView.image = icon;
    } else {
        UIButtonConfiguration *configuration = button.configuration;
        configuration.image = icon;
        button.configuration = configuration;
    }
    if (!button.menu)
        button.menu = SPKAudioPageMenuForButton(button);
    button.showsMenuAsPrimaryAction = [defaultAction isEqualToString:@"none"];
}

static void SPKAudioPageV2LayoutButton(UIViewController *controller) {
    if (!controller)
        return;
    UIView *topActions = SPKAudioPageReadIvar(controller, "topActions");
    UIView *container = [topActions isKindOfClass:UIView.class] ? topActions.superview : nil;
    if (!container || ![SPKUtils getBoolPref:@"downloads_audio_enabled"] ||
        ![SPKUtils getBoolPref:@"downloads_audio_page_button"]) {
        SPKAudioPageV2RemoveButton(controller);
        return;
    }

    UIButton *button = objc_getAssociatedObject(controller, kSPKAudioPageV2HostKey);
    // UIKit animates a stand-in for the button while its menu opens and closes;
    // any frame, alpha or z-order write meanwhile breaks the morph.
    if (SPKAudioPageV2MenuIsTransitioning(button))
        return;

    CGFloat groupAlpha = 0.0;
    UIView *group = SPKAudioPageV2ExpandedGroup(topActions, &groupAlpha);
    CGRect anchor = group ? [container convertRect:group.bounds fromView:group] : CGRectNull;
    CGFloat side = group ? round(CGRectGetHeight(anchor)) : 0.0;
    if (!group || side < 28.0) {
        if (button && !button.hidden)
            button.hidden = YES;
        return;
    }

    BOOL hideOnCapture = [SPKUtils getBoolPref:@"interface_hide_ui_on_capture"];
    NSNumber *mode = objc_getAssociatedObject(button, kSPKAudioPageV2ModeKey);
    if (![button isKindOfClass:UIButton.class] || !mode || mode.boolValue != hideOnCapture) {
        [button removeFromSuperview];
        button = hideOnCapture ? nil : SPKAudioPageV2BuildGlassButton();
        if (!button)
            button = SPKAudioPageV2BuildButton(side);
        objc_setAssociatedObject(button, kSPKAudioPageV2ModeKey, @(hideOnCapture), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(controller, kSPKAudioPageV2HostKey, button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (button.superview != container)
        [container insertSubview:button aboveSubview:topActions];

    BOOL rtl = topActions.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat x = rtl ? CGRectGetMaxX(anchor) + kSPKAudioPageV2Gap : CGRectGetMinX(anchor) - kSPKAudioPageV2Gap - side;
    CGRect frame = CGRectMake(round(x), round(CGRectGetMidY(anchor) - side / 2.0), side, side);
    if (SPKAudioPageV2LinkedButton(group) != button) {
        SPKAudioPageGroupLink *link = [SPKAudioPageGroupLink new];
        link.button = button;
        objc_setAssociatedObject(group, kSPKAudioPageV2GroupLinkKey, link, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGRect bounds = CGRectMake(0.0, 0.0, side, side);
    CGPoint center = CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame));
    // Hidden whenever the group is (the collapsed bar shows the compact group).
    BOOL hidden = groupAlpha < 0.01;
    BOOL moved = !CGRectEqualToRect(button.bounds, bounds) || !CGPointEqualToPoint(button.center, center) ||
                 (button.hidden && !hidden);
    if ([button isKindOfClass:SPKChromeButton.class] && !CGSizeEqualToSize(((SPKChromeButton *)button).customSize, frame.size))
        ((SPKChromeButton *)button).customSize = frame.size;
    // Bounds and center rather than frame: the button can carry the group's transform.
    if (!CGRectEqualToRect(button.bounds, bounds))
        button.bounds = bounds;
    if (!CGPointEqualToPoint(button.center, center))
        button.center = center;
    // The setter mirror follows Instagram's changes as they happen; this only
    // settles the button on first placement and after a menu held layout back.
    if (button.hidden != hidden)
        button.hidden = hidden;
    if (!hidden && fabs(button.alpha - group.alpha) > 0.01)
        button.alpha = group.alpha;
    if (!CGAffineTransformEqualToTransform(button.transform, group.transform))
        button.transform = group.transform;
    if (moved) {
        [button layoutIfNeeded];
        UIView *glass = objc_getAssociatedObject(button, kSPKAudioPageV2GlassKey);
        if (glass)
            SPKChromeGlassMirrorUseSystemGlass(glass, button);
    }
    SPKAudioPageV2RefreshAction(button);
}

%group SPKAudioPageDownloadHooks

%hook UIView
%new - (void)spk_audioPageDownloadTapped:(UIButton *)sender {
if (sender.showsMenuAsPrimaryAction)
    return;
SPKAudioPageRunDefaultAction(sender ?: (UIView *)self);
}
%end

%hook _TtC16IGAudioPageSwift26IGAudioPageHeaderActionBar
- (void)layoutSubviews {
    %orig;
    SPK_PERF_SCOPE(@"AudioPageDownload.layoutSubviews");
    // Only install/reposition if the button doesn't exist yet or the anchor moved.
    // Avoid touching the button mid-animation (menu morph) which breaks Liquid Glass.
    UIView *existing = [(UIView *)self viewWithTag:kSPKAudioPageDownloadButtonTag];
    if ([existing isKindOfClass:UIView.class] && !existing.hidden && !CGRectIsEmpty(existing.frame)) {
        UIView *anchor = SPKAudioPageButtonAnchor((UIView *)self);
        if (anchor) {
            CGFloat side = MAX(28.0, CGRectGetHeight(anchor.frame));
            CGRect expected = CGRectMake(CGRectGetMinX(anchor.frame) - side - 8.0,
                                         CGRectGetMidY(anchor.frame) - side / 2.0,
                                         side, side);
            if (CGRectEqualToRect(existing.frame, expected)) {
                return; // Nothing changed, don't touch the button.
            }
        }
    }
    SPKAudioPageInstallButton((UIView *)self);
}
%end

%end

%group SPKAudioPageV2DownloadHooks

%hook _TtC13IGAudioPageV223IGAudioPageV2TopActions
- (void)layoutSubviews {
    %orig;
    SPK_PERF_SCOPE(@"AudioPageDownload.v2TopActions");
    SPKAudioPageV2LayoutButton(SPKAudioPageControllerForView((UIView *)self));
}
%end

%hook _TtC13IGAudioPageV227IGAudioPageV2ViewController
- (void)viewDidLayoutSubviews {
    %orig;
    SPK_PERF_SCOPE(@"AudioPageDownload.v2Controller");
    SPKAudioPageV2LayoutButton((UIViewController *)self);
}
%end

%end

extern "C" void SPKInstallAudioPageDownloadHooksIfNeeded(void) {
    if (![SPKUtils getBoolPref:@"downloads_audio_enabled"])
        return;
    if (![SPKUtils getBoolPref:@"downloads_audio_page_button"])
        return;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKAudioPageDownloadHooks);
        if (SPKAudioPageV2ControllerClass() && objc_getClass("_TtC13IGAudioPageV223IGAudioPageV2TopActions")) {
            %init(SPKAudioPageV2DownloadHooks);
            SPKAudioPageV2InstallGroupMirror();
        }
    });
}
