#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>

#import "../../InstagramHeaders.h"
#import "../../Shared/Playback/SPKPlaybackPanel.h"
#import "../../Shared/Playback/SPKPlaybackSpeedIndicator.h"
#import "../../Utils.h"
#import "SPKLongformViewer.h"

// The Reels playback panel for the long-form viewer, opened by holding its more button.

static const void *kSPKLongformMoreHoldKey = &kSPKLongformMoreHoldKey;
static NSInteger const kSPKLongformSpeedTag = 921349;
// Whether the open panel grew out of the speed text rather than the more button.
static BOOL sSPKLongformPanelFromSpeed = NO;
// The size of Instagram's top bar glyphs.
static CGFloat const kSPKLongformGlyphSize = 24.0;

static BOOL SPKLongformPlaybackEnabled(void) {
    return SPKPlaybackControlsEnabled(SPKPlaybackSurfaceReels);
}

static NSHashTable<UIViewController *> *SPKLongformLiveViewers(void) {
    static NSHashTable<UIViewController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

// MARK: - Player

static AVPlayer *SPKLongformPlayerInLayer(CALayer *layer, NSUInteger depth) {
    if ([layer isKindOfClass:[AVPlayerLayer class]])
        return ((AVPlayerLayer *)layer).player;
    if (depth >= 6)
        return nil;
    for (CALayer *sublayer in layer.sublayers) {
        AVPlayer *player = SPKLongformPlayerInLayer(sublayer, depth + 1);
        if (player)
            return player;
    }
    return nil;
}

// Instagram plays some of these videos through AVPlayer instead of its own player.
// The viewer only has this view when it does.
static AVPlayer *SPKLongformAVPlayer(UIViewController *viewer) {
    UIView *view = viewer ? [SPKUtils getIvarForObj:viewer name:"avPlayback"] : nil;
    return [view isKindOfClass:[UIView class]] ? SPKLongformPlayerInLayer(view.layer, 0) : nil;
}

static IGVideoView *SPKLongformVideoView(UIViewController *viewer) {
    id view = viewer ? [SPKUtils getIvarForObj:viewer name:"fnfVideoView"] : nil;
    return [view respondsToSelector:@selector(setPlaybackSpeedWithSpeed:)] &&
                   [view respondsToSelector:@selector(seekTo:trigger:withPreciseTime:completion:)] &&
                   [view respondsToSelector:@selector(playbackStatus)]
               ? view
               : nil;
}

static double SPKLongformFiniteSeconds(CMTime time) {
    double seconds = CMTimeGetSeconds(time);
    return isfinite(seconds) && seconds > 0.0 ? seconds : 0.0;
}

static double SPKLongformCurrentTime(UIViewController *viewer) {
    AVPlayer *player = SPKLongformAVPlayer(viewer);
    return player ? SPKLongformFiniteSeconds(player.currentTime) : SPKLongformVideoView(viewer).playbackStatus.currentTime;
}

static double SPKLongformDuration(UIViewController *viewer) {
    AVPlayer *player = SPKLongformAVPlayer(viewer);
    return player ? SPKLongformFiniteSeconds(player.currentItem.duration) : SPKLongformVideoView(viewer).playbackStatus.totalTime;
}

static BOOL SPKLongformIsPlaying(UIViewController *viewer) {
    AVPlayer *player = SPKLongformAVPlayer(viewer);
    if (player)
        return player.timeControlStatus != AVPlayerTimeControlStatusPaused;
    id videoView = SPKLongformVideoView(viewer);
    id<SPKIGVideoPlayable> videoPlayer = videoView ? [SPKUtils getIvarForObj:videoView name:"videoPlayer"] : nil;
    return [videoPlayer respondsToSelector:@selector(hasPlayIntent)] && videoPlayer.hasPlayIntent;
}

static void SPKLongformApplySpeed(UIViewController *viewer, double speed) {
    AVPlayer *player = SPKLongformAVPlayer(viewer);
    if (!player) {
        [SPKLongformVideoView(viewer) setPlaybackSpeedWithSpeed:(float)speed];
        return;
    }
    if (@available(iOS 16.0, *))
        player.defaultRate = (float)speed;
    // Setting a rate on a paused player starts it.
    if (player.rate > 0.0)
        player.rate = (float)speed;
}

static void SPKLongformSeek(UIViewController *viewer, double time, void (^completion)(void)) {
    AVPlayer *player = SPKLongformAVPlayer(viewer);
    if (player) {
        [player seekToTime:CMTimeMakeWithSeconds(time, 600)
            toleranceBefore:kCMTimeZero
             toleranceAfter:kCMTimeZero
          completionHandler:^(__unused BOOL finished) {
              completion();
          }];
        return;
    }
    IGVideoView *videoView = SPKLongformVideoView(viewer);
    if (!videoView) {
        completion();
        return;
    }
    // The handler's arguments are not needed.
    [videoView seekTo:time trigger:0 withPreciseTime:YES completion:^{
        completion();
    }];
}

// Instagram's own toggle, so its play button and paused state stay in step.
static void SPKLongformTogglePlayback(UIViewController *viewer) {
    if ([viewer respondsToSelector:@selector(accessibilityTogglePlayPause)])
        [(IGLongformSurfaceViewController *)viewer accessibilityTogglePlayPause];
}

static double SPKLongformWantedSpeed(UIViewController *viewer) {
    return SPKPlaybackSpeedEffective(SPKPlaybackSurfaceReels, SPKLongformMediaForViewer(viewer));
}

static void SPKLongformUpdateSpeedIndicator(UIViewController *viewer);

static SPKPlaybackTarget *SPKLongformPlaybackTarget(UIViewController *viewer) {
    __weak UIViewController *weakViewer = viewer;
    SPKPlaybackTarget *target = [SPKPlaybackTarget new];
    target.isAvailable = ^BOOL {
        UIViewController *strongViewer = weakViewer;
        return SPKLongformPlaybackEnabled() && strongViewer.viewIfLoaded.window && SPKLongformDuration(strongViewer) > 0.0;
    };
    target.currentTime = ^double {
        return SPKLongformCurrentTime(weakViewer);
    };
    target.duration = ^double {
        return SPKLongformDuration(weakViewer);
    };
    target.isPlaying = ^BOOL {
        return SPKLongformIsPlaying(weakViewer);
    };
    target.seek = ^(double time, void (^completion)(void)) {
        SPKLongformSeek(weakViewer, time, completion);
    };
    target.togglePlayback = ^{
        SPKLongformTogglePlayback(weakViewer);
    };
    target.resumeAfterSeek = ^{
        UIViewController *strongViewer = weakViewer;
        if (!SPKLongformIsPlaying(strongViewer))
            SPKLongformTogglePlayback(strongViewer);
    };
    target.speedItem = ^id {
        return SPKLongformMediaForViewer(weakViewer);
    };
    target.applySpeed = ^(double speed) {
        SPKLongformApplySpeed(weakViewer, speed);
        SPKLongformUpdateSpeedIndicator(weakViewer);
    };
    return target;
}

// MARK: - More button

static UIView *SPKLongformButtonGroup(UIView *trailing) {
    UIView *group = trailing ? [SPKUtils getIvarForObj:trailing name:"groupView"] : nil;
    return [group isKindOfClass:[UIView class]] ? group : nil;
}

static UIView *SPKLongformTrailingForView(UIView *view) {
    Class trailingClass = SPKLongformNavBarGroupClass();
    while (view && ![view isKindOfClass:trailingClass])
        view = view.superview;
    return view;
}

static UIView *SPKLongformTrailingInHost(UIView *navBar) {
    UIView *trailing = navBar ? [SPKUtils getIvarForObj:navBar name:"trailingButtonGroupView"] : nil;
    return [trailing isKindOfClass:SPKLongformNavBarGroupClass()] ? trailing : nil;
}

static NSArray<UIView *> *SPKLongformVisibleButtons(UIView *trailing) {
    UIView *group = SPKLongformButtonGroup(trailing);
    if (!group)
        return @[];
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:group];
    for (NSUInteger cursor = 0; cursor < queue.count && cursor < 60; cursor++) {
        UIView *view = queue[cursor];
        if (view.hidden)
            continue;
        if ([view isKindOfClass:[UIButton class]])
            [buttons addObject:view];
        else
            [queue addObjectsFromArray:view.subviews];
    }
    return buttons;
}

// The buttons are tagged with their index. Instagram adds More last, and in some
// landscape layouts reverses the whole row.
static UIView *SPKLongformMoreButton(UIView *trailing) {
    if (!SPKLongformBoolIvar(trailing, "showsMoreOptions"))
        return nil;
    BOOL reversed = SPKLongformBoolIvar(trailing, "reversesLandscapeItems");
    UIView *found = nil;
    for (UIView *button in SPKLongformVisibleButtons(trailing)) {
        if (!found || (reversed ? button.tag < found.tag : button.tag > found.tag))
            found = button;
    }
    return found;
}

@interface SPKLongformMoreHoldHandler : NSObject <UIGestureRecognizerDelegate>
@end

@implementation SPKLongformMoreHoldHandler

+ (instancetype)shared {
    static SPKLongformMoreHoldHandler *handler;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        handler = [SPKLongformMoreHoldHandler new];
    });
    return handler;
}

- (void)handleHold:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan)
        return;
    [self presentPanelForTrailing:SPKLongformTrailingForView(recognizer.view) speedIndicator:nil];
}

- (void)handleSpeedTap:(UIButton *)indicator {
    [self presentPanelForTrailing:SPKLongformTrailingInHost(indicator.superview) speedIndicator:indicator];
}

- (void)presentPanelForTrailing:(UIView *)trailing speedIndicator:(UIButton *)indicator {
    UIView *group = SPKLongformButtonGroup(trailing);
    UIViewController *viewer = SPKLongformViewerForView(group);
    SPKPlaybackTarget *target = viewer ? SPKLongformPlaybackTarget(viewer) : nil;
    if (!target.isAvailable || !target.isAvailable()) {
        SPKLog(@"ReelsPlayback", @"Long-form panel unavailable: viewer=%d avplayer=%d videoView=%d duration=%.1f",
               viewer != nil, SPKLongformAVPlayer(viewer) != nil, SPKLongformVideoView(viewer) != nil, SPKLongformDuration(viewer));
        return;
    }
    [[UISelectionFeedbackGenerator new] selectionChanged];
    // The speed text goes away at 1x, and the panel then collapses into the more button.
    __weak UIView *weakTrailing = trailing;
    target.fallbackSource = ^UIView * {
        return SPKLongformMoreButton(weakTrailing);
    };
    sSPKLongformPanelFromSpeed = indicator != nil;
    // Tied to the group: a rebuilt button would close the panel.
    SPKPlaybackPanelPresentFromSource(group, indicator ?: SPKLongformMoreButton(trailing), SPKPlaybackSurfaceReels, target);
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (!SPKLongformPlaybackEnabled())
        return NO;
    UIView *button = SPKLongformMoreButton(SPKLongformTrailingForView(gestureRecognizer.view));
    return button && CGRectContainsPoint(button.bounds, [gestureRecognizer locationInView:button]);
}

// Wins against Instagram's hold-for-2x and drag gestures.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
    shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return ![otherGestureRecognizer.view isKindOfClass:[UIScrollView class]];
}
@end

// Added to the whole group, because Instagram rebuilds the buttons inside it.
static void SPKLongformInstallMoreHold(UIView *trailing) {
    UIView *group = SPKLongformButtonGroup(trailing);
    if (!group || objc_getAssociatedObject(group, kSPKLongformMoreHoldKey))
        return;
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:[SPKLongformMoreHoldHandler shared]
                                                                                       action:@selector(handleHold:)];
    hold.minimumPressDuration = 0.4;
    hold.delegate = [SPKLongformMoreHoldHandler shared];
    [group addGestureRecognizer:hold];
    objc_setAssociatedObject(group, kSPKLongformMoreHoldKey, hold, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// MARK: - Speed

// The nav bar each viewer last laid out, for updates that come from the player.
static NSMapTable<UIViewController *, UIView *> *SPKLongformNavBars(void) {
    static NSMapTable<UIViewController *, UIView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSMapTable weakToWeakObjectsMapTable];
    });
    return table;
}

// The next slot on the inner side of the buttons. Measured from the buttons themselves,
// because the group around them is padded. The text can be wider than a glyph, so it
// starts where a glyph's near edge would and grows inwards, keeping the gap even.
static CGRect SPKLongformSpeedFrame(UIView *navBar, NSArray<UIView *> *buttons, CGFloat textWidth) {
    NSMutableArray<NSNumber *> *centers = [NSMutableArray array];
    for (UIView *button in buttons)
        [centers addObject:@(CGRectGetMidX([button convertRect:button.bounds toView:navBar]))];
    [centers sortUsingSelector:@selector(compare:)];

    CGFloat groupCenter = (centers.firstObject.doubleValue + centers.lastObject.doubleValue) / 2.0;
    BOOL onRight = groupCenter >= CGRectGetMidX(navBar.bounds);
    CGFloat inward = onRight ? -1.0 : 1.0;
    CGFloat nearest = onRight ? centers.firstObject.doubleValue : centers.lastObject.doubleValue;
    CGFloat pitch = 44.0;
    if (centers.count > 1) {
        CGFloat next = onRight ? centers[1].doubleValue : centers[centers.count - 2].doubleValue;
        CGFloat measured = fabs(next - nearest);
        if (measured >= kSPKLongformGlyphSize)
            pitch = measured;
    }

    CGFloat nearEdge = nearest + inward * (pitch - kSPKLongformGlyphSize / 2.0);
    CGFloat centerX = nearEdge + inward * textWidth / 2.0;
    CGFloat centerY = CGRectGetMidY([buttons.firstObject convertRect:buttons.firstObject.bounds toView:navBar]);
    // Room to tap, up to where the neighbour's own slot begins.
    CGFloat width = textWidth + MAX(0.0, pitch - kSPKLongformGlyphSize);
    return CGRectMake(centerX - width / 2.0, centerY - 22.0, width, 44.0);
}

// The nav bar can finish its only layout before it is attached to the viewer, so one
// that was never recorded is looked up.
static UIView *SPKLongformNavBar(UIViewController *viewer) {
    UIView *root = viewer.viewIfLoaded;
    if (!root)
        return nil;
    UIView *known = [SPKLongformNavBars() objectForKey:viewer];
    if (known.window)
        return known;
    Class navBarClass = SPKLongformNavBarClass();
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    for (NSUInteger cursor = 0; cursor < queue.count && cursor < 600; cursor++) {
        UIView *view = queue[cursor];
        if ([view isKindOfClass:navBarClass]) {
            [SPKLongformNavBars() setObject:view forKey:viewer];
            return view;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    return nil;
}

static void SPKLongformUpdateSpeedIndicator(UIViewController *viewer) {
    UIView *navBar = SPKLongformNavBar(viewer);
    if (!navBar)
        return;
    UIView *existing = [navBar viewWithTag:kSPKLongformSpeedTag];
    UIView *trailing = SPKLongformTrailingInHost(navBar);
    double speed = SPKLongformWantedSpeed(viewer);
    NSArray<UIView *> *buttons = nil;
    if (SPKLongformPlaybackEnabled() && !SPKPlaybackSpeedIsNormal(speed) && trailing && !trailing.hidden)
        buttons = SPKLongformVisibleButtons(trailing);
    if (buttons.count == 0) {
        [existing removeFromSuperview];
        return;
    }

    UIButton *indicator = [existing isKindOfClass:[UIButton class]] ? (UIButton *)existing : nil;
    if (!indicator) {
        indicator = SPKPlaybackSpeedIndicatorCreate();
        indicator.tag = kSPKLongformSpeedTag;
        [indicator addTarget:[SPKLongformMoreHoldHandler shared]
                      action:@selector(handleSpeedTap:)
            forControlEvents:UIControlEventTouchUpInside];
        [navBar addSubview:indicator];
    }
    SPKPlaybackSpeedIndicatorSetSpeed(indicator, speed);
    CGFloat textWidth = ceil([SPKPlaybackSpeedIndicatorLabel(indicator) sizeThatFits:CGSizeMake(CGFLOAT_MAX, 28.0)].width);
    CGRect frame = SPKLongformSpeedFrame(navBar, buttons, textWidth);
    if (!CGRectEqualToRect(indicator.frame, frame))
        indicator.frame = frame;
    if (indicator.alpha != trailing.alpha)
        indicator.alpha = trailing.alpha;
    // Passing through 1x rebuilds the text under a panel that was opened from it.
    if (sSPKLongformPanelFromSpeed)
        SPKPlaybackPanelAdoptSource(SPKLongformButtonGroup(trailing), indicator);
}

// Player updates come often, so only a changed speed touches the views.
static void SPKLongformRefreshSpeedIndicatorIfChanged(UIViewController *viewer) {
    UIView *existing = [[SPKLongformNavBars() objectForKey:viewer] viewWithTag:kSPKLongformSpeedTag];
    double speed = SPKLongformWantedSpeed(viewer);
    NSString *wanted = SPKPlaybackSpeedIsNormal(speed) ? nil : SPKPlaybackSpeedLabel(speed);
    if (wanted == existing.accessibilityValue || [wanted isEqualToString:existing.accessibilityValue])
        return;
    SPKLongformUpdateSpeedIndicator(viewer);
}

static void SPKLongformTrailingDidLayout(UIView *trailing) {
    Class navBarClass = SPKLongformNavBarClass();
    UIView *navBar = trailing.superview;
    while (navBar && ![navBar isKindOfClass:navBarClass])
        navBar = navBar.superview;
    UIViewController *viewer = navBar.window ? SPKLongformViewerForView(navBar) : nil;
    if (!viewer)
        return;
    [SPKLongformNavBars() setObject:navBar forKey:viewer];
    // The buttons are placed by the group's own layout, which runs after this one.
    [SPKLongformButtonGroup(trailing) layoutIfNeeded];
    SPKLongformUpdateSpeedIndicator(viewer);
}

// MARK: - Hooks

%group SPKLongformPlaybackHooks

%hook IGLongformVideoNavBarTrailingButtonGroupView
- (void)layoutSubviews {
    %orig;
    SPKLongformInstallMoreHold((UIView *)self);
    SPKLongformTrailingDidLayout((UIView *)self);
}
%end

%hook IGLongformSurfaceViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    UIViewController *viewer = (UIViewController *)self;
    [SPKLongformLiveViewers() addObject:viewer];
    // 1x is not forced, since Instagram's own menu may have set another speed.
    double wanted = SPKLongformWantedSpeed(viewer);
    if (!SPKPlaybackSpeedIsNormal(wanted))
        SPKLongformApplySpeed(viewer, wanted);
    SPKLongformUpdateSpeedIndicator(viewer);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    SPKPlaybackPanelDismiss(NO);
    if (SPKPlaybackSpeedCurrentScope(SPKPlaybackSurfaceReels) != SPKPlaybackSpeedScopeAlways)
        SPKPlaybackSpeedEndSession(SPKPlaybackSurfaceReels);
    // After the session ends, so this video goes back to 1x with it.
    [SPKLongformLiveViewers() removeObject:(UIViewController *)self];
}

// Instagram returns to 1x when a video loads and when its hold-for-2x ends. Only that
// reset is replaced, so its 2x and the speeds in its own menu are left alone.
- (void)videoView:(id)view didUpdatePlaybackStatus:(id)status {
    %orig(view, status);
    if (!SPKLongformPlaybackEnabled())
        return;
    SPKLongformRefreshSpeedIndicatorIfChanged((UIViewController *)self);
    double wanted = SPKLongformWantedSpeed((UIViewController *)self);
    if (SPKPlaybackSpeedIsNormal(wanted) || ![view respondsToSelector:@selector(playbackSpeed)])
        return;
    NSNumber *current = [(IGVideoView *)view playbackSpeed];
    if ([current isKindOfClass:[NSNumber class]] && SPKPlaybackSpeedIsNormal(current.doubleValue))
        SPKLongformApplySpeed((UIViewController *)self, wanted);
}
%end

%end

extern "C" void SPKInstallLongformPlaybackControlsHooksIfNeeded(void) {
    Class groupClass = SPKLongformNavBarGroupClass();
    if (!SPKLongformViewerIsAvailable() || !groupClass)
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Covers a scope change made in Settings; the panel applies its own speeds.
        [[NSNotificationCenter defaultCenter] addObserverForName:SPKPlaybackSpeedDidChangeNotification
                                                          object:nil
                                                           queue:nil
                                                      usingBlock:^(NSNotification *notification) {
                                                          if ([notification.object integerValue] != SPKPlaybackSurfaceReels)
                                                              return;
                                                          for (UIViewController *viewer in SPKLongformLiveViewers().allObjects) {
                                                              SPKLongformApplySpeed(viewer, SPKLongformWantedSpeed(viewer));
                                                              SPKLongformUpdateSpeedIndicator(viewer);
                                                          }
                                                      }];
        %init(SPKLongformPlaybackHooks,
                       IGLongformVideoNavBarTrailingButtonGroupView = groupClass,
                       IGLongformSurfaceViewController = SPKLongformSurfaceClass());
    });
}
