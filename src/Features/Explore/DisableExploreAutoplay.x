#import "../../AssetUtils.h"
#import "../../Shared/UI/SPKChrome.h"
#import "../../Utils.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

// ---------------------------------------------------------------------------
// Disable Explore autoplay.
//
// Explore never builds the feed's playback strategy, so the feed toggle cannot
// reach it. Its grid picks one of several Explore strategies and hands them to a
// playback coordinator, which drives every tile through its playback session's
// -applyCoordinatedEvent:withContext:. The session event values are 0 pause,
// 1 prepare, 2 start and 3 stop (identical on 410 and current builds).
//
// When the setting is on, a prepare or start sent to a tile inside the Explore
// grid becomes a stop, so no tile ever holds a player: a prepared one could be
// resumed by other paths (tab switches, appearance changes) and flashes frames
// over tiles without a cover. Opening a tile still plays it in the viewer, which
// has its own coordinator. The preference is read on every event, so the switch
// applies without a restart.
//
// Backstops cover playback that does not come from the coordinator: a direct
// -startPlayback on a grid cell is dropped, and a grid video that starts
// rendering anyway while Explore is the visible screen is paused at once. Video
// tiles are also told to load their real cover instead of waiting for a frame.
//
// Motion was the grid's only cue that a tile is a carousel: it cycled its images.
// With it still, carousel tiles get a small corner badge (its own setting).
// ---------------------------------------------------------------------------

static NSString *const kSPKExploreDisableAutoplayKey = @"explore_disable_autoplay";
static NSString *const kSPKExploreCarouselBadgeKey = @"explore_carousel_badge";

static const long long kSPKPlaybackEventPrepare = 1;
static const long long kSPKPlaybackEventStart = 2;
static const long long kSPKPlaybackEventStop = 3;
// The reason Instagram's coordinator pauses with when an event carries no context.
static const long long kSPKVideoPauseReasonCoordinator = 3;

static BOOL SPKExploreAutoplayDisabled(void) {
    return [SPKUtils getBoolPref:kSPKExploreDisableAutoplayKey];
}

static BOOL SPKIsExploreGridViewController(id object) {
    Class objcGrid = SPKCachedClass("IGExploreGridViewController");
    Class swiftGrid = SPKCachedClass("_TtC28IGExploreViewControllerSwift32IGExploreGridViewControllerSwift");
    return (objcGrid && [object isKindOfClass:objcGrid]) || (swiftGrid && [object isKindOfClass:swiftGrid]);
}

static UIViewController *SPKExploreGridForView(UIView *view) {
    for (UIResponder *responder = view; responder; responder = responder.nextResponder) {
        if ([responder isKindOfClass:[UIViewController class]] && SPKIsExploreGridViewController(responder))
            return (UIViewController *)responder;
    }
    return nil;
}

// Whether Explore is the screen being shown, or the one a pop is returning to:
// the grid or a parent of it is the top of its navigation stack and presents
// nothing. While a reel opened from the grid is on screen this is NO, so a player
// the viewer borrowed from a tile is never paused from here.
static BOOL SPKExploreGridIsFrontmost(UIViewController *grid) {
    if (!grid.viewIfLoaded.window)
        return NO;
    UIViewController *top = grid.navigationController.topViewController;
    if (!top)
        return grid.presentedViewController == nil;
    for (UIViewController *candidate = grid; candidate; candidate = candidate.parentViewController) {
        if (candidate == top)
            return top.presentedViewController == nil;
    }
    return NO;
}

static UIView *SPKSessionView(id session) {
    if (![session respondsToSelector:@selector(view)])
        return nil;
    id view = ((id (*)(id, SEL))objc_msgSend)(session, @selector(view));
    return [view isKindOfClass:[UIView class]] ? view : nil;
}

#pragma mark - Coordinator events

static long long SPKExploreFilteredPlaybackEvent(id session, long long event) {
    // Prepare is blocked too: a prepared tile holds a live player that other paths
    // (tab switches, appearance changes, the viewer's handoff) can resume, and
    // that flashes frames over tiles that have no cover. Stop leaves the tile on its
    // thumbnail with no player at all. The cheap checks come first: this runs for
    // every coordinated event while scrolling.
    if (event != kSPKPlaybackEventStart && event != kSPKPlaybackEventPrepare)
        return event;
    if (!SPKExploreAutoplayDisabled())
        return event;
    UIView *view = SPKSessionView(session);
    if (view && SPKExploreGridForView(view))
        return kSPKPlaybackEventStop;
    return event;
}

// Grid tiles, top reels, channels and ads.
static void (*orig_discoveryGridApplyEvent)(id, SEL, long long, id);
static void spk_discoveryGridApplyEvent(id self, SEL _cmd, long long event, id context) {
    orig_discoveryGridApplyEvent(self, _cmd, SPKExploreFilteredPlaybackEvent(self, event), context);
}

// Live video tiles (current builds only).
static void (*orig_liveGridApplyEvent)(id, SEL, long long, id);
static void spk_liveGridApplyEvent(id self, SEL _cmd, long long event, id context) {
    orig_liveGridApplyEvent(self, _cmd, SPKExploreFilteredPlaybackEvent(self, event), context);
}

#pragma mark - Direct playback on grid cells

static void (*orig_videoCellStartPlayback)(id, SEL);
static void spk_videoCellStartPlayback(UIView *self, SEL _cmd) {
    if (SPKExploreAutoplayDisabled() && SPKExploreGridForView(self))
        return;
    orig_videoCellStartPlayback(self, _cmd);
}

static void (*orig_carouselCellStartPlayback)(id, SEL);
static void spk_carouselCellStartPlayback(UIView *self, SEL _cmd) {
    if (SPKExploreAutoplayDisabled() && SPKExploreGridForView(self))
        return;
    orig_carouselCellStartPlayback(self, _cmd);
}

// A grid video whose player began rendering frames, whatever started it. Only
// while Explore is the visible screen, so the viewer's borrowed player is safe.
static void SPKExploreEnforcePaused(UIView *cell) {
    if (!SPKExploreAutoplayDisabled() || ![cell respondsToSelector:@selector(pausePlaybackWithReason:)])
        return;
    UIViewController *grid = SPKExploreGridForView(cell);
    if (grid && SPKExploreGridIsFrontmost(grid))
        ((void (*)(id, SEL, long long))objc_msgSend)(cell, @selector(pausePlaybackWithReason:), kSPKVideoPauseReasonCoordinator);
}

static void (*orig_videoCellDidInitialPlay)(id, SEL, id, id);
static void spk_videoCellDidInitialPlay(UIView *self, SEL _cmd, id videoView, id status) {
    orig_videoCellDidInitialPlay(self, _cmd, videoView, status);
    SPKExploreEnforcePaused(self);
}

static void (*orig_videoCellDidUnpause)(id, SEL, id);
static void spk_videoCellDidUnpause(UIView *self, SEL _cmd, id videoView) {
    orig_videoCellDidUnpause(self, _cmd, videoView);
    SPKExploreEnforcePaused(self);
}

#pragma mark - Carousel badge

// Matches Instagram's view count badge on reel tiles: a 12pt glyph inset 6pt from
// the side and 7pt from the edge it sits on.
static const CGFloat kSPKExploreGlyphSize = 12.0;
static const CGFloat kSPKExploreGlyphSideInset = 6.0;
static const CGFloat kSPKExploreGlyphEdgeInset = 7.0;
static const NSInteger kSPKExploreGlyphTag = 0x53504B43;

static UIImage *SPKExploreCarouselGlyph(void) {
    static UIImage *glyph;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        glyph = [[SPKAssetUtils instagramIconNamed:@"carousel_filled" pointSize:kSPKExploreGlyphSize]
            imageWithTintColor:UIColor.whiteColor
                 renderingMode:UIImageRenderingModeAlwaysOriginal];
    });
    return glyph;
}

static const long long kSPKMediaTypeCarousel = 8;

// The post behind a grid tile, read from the section's grid item. Cheap property
// reads only; a carousel's children are never resolved here.
static id SPKExploreSectionMedia(id sectionController) {
    Ivar gridItemIvar = class_getInstanceVariable([sectionController class], "_gridItem");
    id gridItem = gridItemIvar ? object_getIvar(sectionController, gridItemIvar) : nil;
    id model = [gridItem respondsToSelector:@selector(model)] ? ((id (*)(id, SEL))objc_msgSend)(gridItem, @selector(model)) : nil;
    return [model respondsToSelector:@selector(media)] ? ((id (*)(id, SEL))objc_msgSend)(model, @selector(media)) : nil;
}

// Carousel tiles are plain thumbnail cells, so the post decides. Current builds
// dropped -isCarousel from the media model; the media type enum (8 = carousel)
// exists on every supported build.
static BOOL SPKExploreMediaIsCarousel(id media) {
    if ([media respondsToSelector:@selector(isCarousel)])
        return ((BOOL (*)(id, SEL))objc_msgSend)(media, @selector(isCarousel));
    if ([media respondsToSelector:@selector(mediaTypeEnum)])
        return ((long long (*)(id, SEL))objc_msgSend)(media, @selector(mediaTypeEnum)) == kSPKMediaTypeCarousel;
    return NO;
}

// Only carousels get a glyph: reels already carry Instagram's view count and
// long-form videos are wider tiles, while a carousel with a still cover looks
// exactly like a single photo once its images stop cycling.
static BOOL SPKExploreTileIsCarousel(id sectionController, UICollectionViewCell *cell) {
    Class carouselCell = SPKCachedClass("IGDiscoveryGridCarouselCell");
    if (carouselCell && [cell isKindOfClass:carouselCell])
        return YES;
    return SPKExploreMediaIsCarousel(SPKExploreSectionMedia(sectionController));
}

// Set while Instagram configures an Explore grid tile with the setting on (main
// thread only), so the cover hook below only touches Explore tiles.
static BOOL sSPKConfiguringExploreTile = NO;

// With autoplay previews a video tile can skip its thumbnail and wait for the
// video's first frame instead. Tiles that never play then stay blank (white or a
// flat color) and only flash a frame when the player prepares, so Explore tiles
// always load the real cover while autoplay is off.
static void (*orig_videoCellSetUsesVideoCover)(id, SEL, BOOL);
static void spk_videoCellSetUsesVideoCover(UIView *self, SEL _cmd, BOOL usesVideoCover) {
    if (sSPKConfiguringExploreTile)
        usesVideoCover = NO;
    orig_videoCellSetUsesVideoCover(self, _cmd, usesVideoCover);
}

// Whether Instagram already draws its own corner glyph on this tile (the classic
// thumbnail's right glyph), so the carousel badge never doubles up.
static BOOL SPKTileShowsNativeRightGlyph(UICollectionViewCell *cell) {
    Class thumbnailClass = SPKCachedClass("IGMediaThumbnailView");
    Ivar glyphIvar = thumbnailClass ? class_getInstanceVariable(thumbnailClass, "_rightGlyphView") : NULL;
    if (!glyphIvar)
        return NO;
    for (UIView *child in cell.contentView.subviews) {
        if (![child isKindOfClass:thumbnailClass])
            continue;
        UIImageView *glyph = object_getIvar(child, glyphIvar);
        return [glyph isKindOfClass:[UIImageView class]] && glyph.image && !glyph.hidden && glyph.alpha > 0.01;
    }
    return NO;
}

// The badge's glyph is laid out by hand: the capture canvas it lives in starts at
// zero size and is sized later by constraints, so an autoresizing glyph would grow
// by the badge's whole size when the canvas catches up.
@interface SPKExploreCarouselBadgeView : SPKChromeCanvas
@property (nonatomic, strong) UIImageView *glyphView;
@end

@implementation SPKExploreCarouselBadgeView

- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *container = self.glyphView.superview;
    if (container)
        self.glyphView.frame = container.bounds;
}

@end

// Shows or hides Sparkle's carousel badge on a tile. Called on every configure,
// so a reused cell never keeps a badge from the post it showed before. The glyph
// sits in a capture canvas, so Hide UI on Capture keeps it out of screenshots.
static void SPKExploreSetCarouselGlyph(UICollectionViewCell *cell, BOOL visible) {
    UIView *host = cell.contentView;
    SPKExploreCarouselBadgeView *badge = (SPKExploreCarouselBadgeView *)[host viewWithTag:kSPKExploreGlyphTag];
    if (![badge isKindOfClass:[SPKExploreCarouselBadgeView class]])
        badge = nil;
    if (!visible) {
        badge.hidden = YES;
        return;
    }
    if (!badge) {
        badge = [[SPKExploreCarouselBadgeView alloc] initWithFrame:CGRectMake(0.0, 0.0, kSPKExploreGlyphSize, kSPKExploreGlyphSize)];
        badge.translatesAutoresizingMaskIntoConstraints = YES;
        badge.tag = kSPKExploreGlyphTag;
        badge.userInteractionEnabled = NO;
        badge.isAccessibilityElement = NO;
        badge.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleBottomMargin;
        UIImageView *glyphView = [[UIImageView alloc] initWithImage:SPKExploreCarouselGlyph()];
        glyphView.autoresizingMask = UIViewAutoresizingNone;
        glyphView.contentMode = UIViewContentModeScaleAspectFit;
        // Inside the canvas, so the shadow is redacted along with the glyph.
        glyphView.layer.shadowColor = UIColor.blackColor.CGColor;
        glyphView.layer.shadowOpacity = 0.25;
        glyphView.layer.shadowRadius = 2.0;
        glyphView.layer.shadowOffset = CGSizeZero;
        badge.glyphView = glyphView;
        [badge.contentContainer addSubview:glyphView];
        [host addSubview:badge];
    }
    badge.frame = CGRectMake(CGRectGetWidth(host.bounds) - kSPKExploreGlyphSideInset - kSPKExploreGlyphSize, kSPKExploreGlyphEdgeInset,
                             kSPKExploreGlyphSize, kSPKExploreGlyphSize);
    badge.hidden = NO;
    [badge setNeedsLayout];
    [host bringSubviewToFront:badge];
}

static id (*orig_mediaSectionCellForItem)(id, SEL, NSInteger);
static id spk_mediaSectionCellForItem(id self, SEL _cmd, NSInteger index) {
    BOOL disabled = SPKExploreAutoplayDisabled();
    id viewController = [self respondsToSelector:@selector(viewController)] ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(viewController)) : nil;
    BOOL inExplore = SPKIsExploreGridViewController(viewController);
    BOOL scoped = disabled && inExplore && NSThread.isMainThread;
    if (scoped)
        sSPKConfiguringExploreTile = YES;
    UICollectionViewCell *cell = orig_mediaSectionCellForItem(self, _cmd, index);
    if (scoped)
        sSPKConfiguringExploreTile = NO;
    if (![cell isKindOfClass:[UICollectionViewCell class]] || !NSThread.isMainThread)
        return cell;
    BOOL carousel = scoped && [SPKUtils getBoolPref:kSPKExploreCarouselBadgeKey] && SPKExploreTileIsCarousel(self, cell) && !SPKTileShowsNativeRightGlyph(cell);
    SPKExploreSetCarouselGlyph(cell, carousel);
    return cell;
}

#pragma mark - Install

static BOOL SPKClassOwnsMethod(Class cls, SEL selector) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    BOOL owns = NO;
    for (unsigned int i = 0; i < count; i++) {
        if (method_getName(methods[i]) == selector) {
            owns = YES;
            break;
        }
    }
    free(methods);
    return owns;
}

// Only hooks a class that implements the method itself, so a shared superclass
// (the view-backed session, the thumbnail cell) is never wrapped.
static void SPKHookOwnMethod(Class cls, SEL selector, IMP replacement, IMP *original) {
    if (cls && SPKClassOwnsMethod(cls, selector))
        MSHookMessageEx(cls, selector, replacement, original);
}

// Installed regardless of the setting: the preference is read on every call.
void SPKInstallDisableExploreAutoplayHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SEL applyEvent = @selector(applyCoordinatedEvent:withContext:);
        SPKHookOwnMethod(SPKCachedClass("IGDiscoveryGridPlaybackSession"), applyEvent, (IMP)spk_discoveryGridApplyEvent,
                         (IMP *)&orig_discoveryGridApplyEvent);
        SPKHookOwnMethod(SPKCachedClass("_TtC28IGExploreViewControllerSwift32IGExploreLiveGridPlaybackSession"), applyEvent,
                         (IMP)spk_liveGridApplyEvent, (IMP *)&orig_liveGridApplyEvent);

        Class videoCell = SPKCachedClass("IGDiscoveryGridVideoCell");
        SPKHookOwnMethod(videoCell, @selector(startPlayback), (IMP)spk_videoCellStartPlayback, (IMP *)&orig_videoCellStartPlayback);
        SPKHookOwnMethod(videoCell, @selector(videoView:didInitialPlayWithStatus:), (IMP)spk_videoCellDidInitialPlay,
                         (IMP *)&orig_videoCellDidInitialPlay);
        SPKHookOwnMethod(videoCell, @selector(videoViewDidUnpause:), (IMP)spk_videoCellDidUnpause, (IMP *)&orig_videoCellDidUnpause);
        SPKHookOwnMethod(videoCell, @selector(setUsesVideoCoverForAutoplay:), (IMP)spk_videoCellSetUsesVideoCover,
                         (IMP *)&orig_videoCellSetUsesVideoCover);
        SPKHookOwnMethod(SPKCachedClass("IGDiscoveryGridCarouselCell"), @selector(startPlayback), (IMP)spk_carouselCellStartPlayback,
                         (IMP *)&orig_carouselCellStartPlayback);

        SPKHookOwnMethod(SPKCachedClass("IGDiscoveryMediaSectionController"), @selector(cellForItemAtIndex:),
                         (IMP)spk_mediaSectionCellForItem, (IMP *)&orig_mediaSectionCellForItem);
    });
}
