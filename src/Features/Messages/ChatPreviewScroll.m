#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

#import "ChatPreviewOpenAtMessage.h"
#import "../../Shared/Messages/SPKDirectInboxMenu.h"
#import "../../Utils.h"
#import "../../Settings/SPKPreferenceAvailability.h"

// Size and scrolling for the chat preview above an inbox thread's long-press menu.
//
// UIKit never hands touches to a context menu preview. The preview controller's
// view stays in a hidden, non-interactive transition view, and the platter on screen
// shows it through a portal that mirrors it live. Touches on the platter go to the
// menu container's own pan, which drags the whole menu. So scrolling cannot be
// switched on in place. Instead a transparent scroll view is laid over the platter,
// and its offset is copied onto the hidden message list. The portal shows each
// change immediately, and the proxy gives native deceleration and bounce. Message
// cells never receive a touch, so nothing in the chat can be liked, played or
// opened from the preview.

static NSString *const kSPKMessagePreviewSizeKey = @"msgs_chat_preview_size";
static NSString *const kSPKMessagePreviewScrollKey = @"msgs_chat_preview_scroll";
static NSString *const kSPKMessagePreviewLoadOlderKey = @"msgs_chat_preview_load_older";

static const void *kSPKMessagePreviewScrollerKey = &kSPKMessagePreviewScrollerKey;

static CGFloat SPKMessagePreviewHeightFactor(void) {
    NSString *size = [SPKUtils getStringPref:kSPKMessagePreviewSizeKey];
    if ([size isEqualToString:@"small"])
        return 0.30;
    if ([size isEqualToString:@"medium"])
        return 0.45;
    // Large, and any value from an earlier build ("default", "max").
    return 0.62;
}

static UIWindow *SPKMessagePreviewActiveWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive || ![scene isKindOfClass:[UIWindowScene class]])
            continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow)
                return window;
        }
    }
    return nil;
}

static BOOL SPKMessagePreviewClassHasPrefix(id object, NSString *prefix) {
    return [NSStringFromClass([object class]) hasPrefix:prefix];
}

/// Instagram's message list: the largest scroll view in the preview.
static UIScrollView *SPKMessagePreviewFindMessageList(UIView *root) {
    UIScrollView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *view = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if ([view isKindOfClass:[UIScrollView class]] && !view.hidden) {
            CGFloat area = CGRectGetWidth(view.bounds) * CGRectGetHeight(view.bounds);
            if (area > bestArea) {
                best = (UIScrollView *)view;
                bestArea = area;
            }
            // Message cells may nest their own scroll views; only the list matters.
            continue;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    return best;
}

/// Whether the list is drawn upside down, the usual way of keeping a chat's newest
/// message at the bottom.
static BOOL SPKMessagePreviewListIsFlipped(UIScrollView *list, UIView *root) {
    BOOL flipped = NO;
    for (UIView *view = list; view && view != root.superview; view = view.superview) {
        if (view.transform.d < 0)
            flipped = !flipped;
    }
    return flipped;
}

static UIView *SPKMessagePreviewFindView(UIView *root, BOOL (^match)(UIView *view)) {
    if (match(root))
        return root;
    for (UIView *subview in root.subviews) {
        UIView *found = SPKMessagePreviewFindView(subview, match);
        if (found)
            return found;
    }
    return nil;
}

/// Whether one of `layer`'s own sublayers (not those of its subviews) is a portal
/// showing `source`.
static BOOL SPKMessagePreviewLayerMirrors(CALayer *layer, CALayer *source, NSInteger depth) {
    static SEL sourceLayerSelector;
    if (!sourceLayerSelector)
        sourceLayerSelector = NSSelectorFromString(@"sourceLayer");
    if (depth > 8 || !layer || !source)
        return NO;
    for (CALayer *sublayer in layer.sublayers) {
        // A sublayer backing a view belongs to that view's own search.
        if ([sublayer.delegate isKindOfClass:[UIView class]])
            continue;
        if ([sublayer respondsToSelector:sourceLayerSelector]) {
            CALayer *mirrored = ((id (*)(id, SEL))objc_msgSend)(sublayer, sourceLayerSelector);
            // The portal may show a wrapper UIKit put around the preview.
            if ([mirrored isKindOfClass:[CALayer class]]) {
                NSInteger hops = 0;
                for (CALayer *candidate = source; candidate && hops < 3; candidate = candidate.superlayer, hops++) {
                    if (candidate == mirrored)
                        return YES;
                }
            }
        }
        if (SPKMessagePreviewLayerMirrors(sublayer, source, depth + 1))
            return YES;
    }
    return NO;
}

/// The radius the platter rounds the preview with. Before iOS 26 it is a plain
/// corner radius on one of the platter's layers. From iOS 26 the platter is rounded
/// while it is rendered and no layer reports it; its continuous corner reaches
/// about 33 points along each edge, measured on iOS 27.
static CGFloat SPKMessagePreviewCornerRadius(CALayer *layer, NSInteger depth) {
    if (!layer || depth > 4)
        return 0;
    if (layer.cornerRadius > 0)
        return layer.cornerRadius;
    for (CALayer *sublayer in layer.sublayers) {
        CGFloat radius = SPKMessagePreviewCornerRadius(sublayer, depth + 1);
        if (radius > 0)
            return radius;
    }
    return 0;
}

static CGFloat SPKMessagePreviewCornerExtent(UIView *platter) {
    CGFloat radius = SPKMessagePreviewCornerRadius(platter.layer, 0);
    if (radius > 0)
        return platter.layer.cornerCurve == kCACornerCurveContinuous ? radius * 1.53 : radius;
    if (@available(iOS 26.0, *))
        return 34;
    return 0;
}

// Instagram's message list controller exposes this from 455 on; it fetches the
// page before the oldest loaded message.
@protocol SPKMessagePreviewPaging <NSObject>
- (void)loadPreviousMessages;
@end

@class SPKMessagePreviewScrollProxy;

@interface SPKMessagePreviewScroller : NSObject <UIScrollViewDelegate>
@property (nonatomic, weak) UIViewController *preview;
@property (nonatomic, weak) UIScrollView *list;
@property (nonatomic, weak) UIView *container;
@property (nonatomic, strong) SPKMessagePreviewScrollProxy *proxy;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, assign) CGFloat desiredHeight;
@property (nonatomic, assign) CFTimeInterval searchDeadline;
@property (nonatomic, assign) BOOL flipped;
@property (nonatomic, assign) BOOL syncing;
@property (nonatomic, assign) CGFloat lastListOffset;
@property (nonatomic, assign) CGFloat lastListRange;
@property (nonatomic, weak) id pagingTarget;
@property (nonatomic, assign) BOOL pagingResolved;
@property (nonatomic, assign) CGFloat pagingRequestRange;
@property (nonatomic, assign) CFTimeInterval pagingRequestTime;
@property (nonatomic, weak) UIView *platter;
@property (nonatomic, strong) UIView *loadingView;
@property (nonatomic, assign) BOOL pagingInFlight;
@property (nonatomic, assign) CGSize outlineSize;
- (void)stop;
@end

@interface SPKMessagePreviewScrollProxy : UIScrollView
@property (nonatomic, weak) SPKMessagePreviewScroller *scroller;
@end


@implementation SPKMessagePreviewScrollProxy

// Every drag that starts on the preview belongs to the preview: the menu's own
// pans (dragging the menu, expanding it, scrolling it) wait for this one, which
// begins for any direction. Dragging outside the preview still moves the menu.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    if (gestureRecognizer == self.panGestureRecognizer && [other isKindOfClass:[UIPanGestureRecognizer class]] &&
        other.view && [self isDescendantOfView:other.view]) {
        return YES;
    }
    if ([UIScrollView instancesRespondToSelector:_cmd]) {
        struct objc_super superInfo = {self, [UIScrollView class]};
        return ((BOOL (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(&superInfo, _cmd, gestureRecognizer, other);
    }
    return NO;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window)
        [self.scroller stop];
}

@end

@implementation SPKMessagePreviewScroller

- (void)startWithPreview:(UIViewController *)preview desiredHeight:(CGFloat)height {
    self.preview = preview;
    self.desiredHeight = height;
    // The menu appears a fraction of a second after the preview is built; give it
    // ample time on slow devices, then give up quietly.
    self.searchDeadline = CACurrentMediaTime() + 2.5;
    self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick)];
    [self.displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)stop {
    [self.displayLink invalidate];
    self.displayLink = nil;
    [self.proxy removeFromSuperview];
    [self.loadingView removeFromSuperview];
    self.loadingView = nil;
    self.proxy.delegate = nil;
    self.proxy = nil;
}

- (void)tick {
    UIViewController *preview = self.preview;
    if (!preview) {
        [self stop];
        return;
    }
    if (self.desiredHeight > 0 && fabs(preview.preferredContentSize.height - self.desiredHeight) > 0.5)
        preview.preferredContentSize = CGSizeMake(preview.preferredContentSize.width, self.desiredHeight);

    if (!self.proxy) {
        if (CACurrentMediaTime() > self.searchDeadline) {
            SPKLog(@"Messages", @"[Sparkle MessagePreview] Scroll not attached: no preview platter found");
            [self stop];
            return;
        }
        [self attachIfPossible];
        return;
    }
    [self updateOutline];
    [self followList];
}

/// Without scrolling, only the chosen height is kept applied while the menu opens:
/// the controller may set its own size as it loads.
- (void)tickSizeOnly {
    UIViewController *preview = self.preview;
    if (!preview || CACurrentMediaTime() > self.searchDeadline) {
        [self stop];
        return;
    }
    if (self.desiredHeight > 0 && fabs(preview.preferredContentSize.height - self.desiredHeight) > 0.5)
        preview.preferredContentSize = CGSizeMake(preview.preferredContentSize.width, self.desiredHeight);
}

/// The proxy is a rectangle over a rounded platter. Its scroll indicator is kept
/// off the corners, which would otherwise cut into it at either end.
- (void)updateOutline {
    SPKMessagePreviewScrollProxy *proxy = self.proxy;
    UIView *platter = self.platter;
    if (!proxy || !platter || self.outlineSize.height > 0)
        return;
    CGFloat extent = SPKMessagePreviewCornerExtent(platter);
    self.outlineSize = proxy.bounds.size;
    if (extent <= 0)
        return;
    proxy.verticalScrollIndicatorInsets = UIEdgeInsetsMake(extent, 0, extent, 0);
}

/// The platter on screen showing the preview, found through the portal that
/// mirrors it, or the preview's own superview where UIKit hosts it directly.
/// The menu container, which UIKit adds near the top of a window: only the top
/// two levels of each window are looked at, front to back, so the app's own view
/// tree is never walked.
- (UIView *)menuContainerNearView:(UIView *)previewView {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    if (previewView.window)
        [windows addObject:previewView.window];
    UIWindowScene *scene = previewView.window.windowScene ?: SPKMessagePreviewActiveWindow().windowScene;
    for (UIWindow *window in scene.windows.reverseObjectEnumerator) {
        if (![windows containsObject:window])
            [windows addObject:window];
    }
    for (UIWindow *window in windows) {
        for (UIView *top in window.subviews.reverseObjectEnumerator) {
            if (SPKMessagePreviewClassHasPrefix(top, @"_UIContextMenuContainer"))
                return top;
            for (UIView *child in top.subviews.reverseObjectEnumerator) {
                if (SPKMessagePreviewClassHasPrefix(child, @"_UIContextMenuContainer"))
                    return child;
            }
        }
    }
    return nil;
}

/// The platter on screen showing the preview, found through the portal that
/// mirrors it, or the preview's own superview where UIKit hosts it directly.
- (UIView *)platterForPreviewView:(UIView *)previewView {
    UIView *container = self.container;
    if (!container.window) {
        container = [self menuContainerNearView:previewView];
        self.container = container;
    }
    if (container) {
        // The menu also keeps a portal of the pressed cell for its lift animation,
        // so a portal only counts when its source is the preview itself.
        SEL sourceViewSelector = NSSelectorFromString(@"sourceView");
        UIView *portal = SPKMessagePreviewFindView(container, ^BOOL(UIView *view) {
            if (!SPKMessagePreviewClassHasPrefix(view, @"_UIPortalView") || ![view respondsToSelector:sourceViewSelector])
                return NO;
            UIView *source = ((id (*)(id, SEL))objc_msgSend)(view, sourceViewSelector);
            return [source isKindOfClass:[UIView class]] &&
                   (source == previewView || [previewView isDescendantOfView:source] || [source isDescendantOfView:previewView]);
        });
        if (portal.superview)
            return portal.superview;

        // iOS 27 mirrors the preview with a portal layer inside the platter's morph
        // layers, with no view of its own.
        UIView *layerHost = SPKMessagePreviewFindView(container, ^BOOL(UIView *view) {
            return SPKMessagePreviewLayerMirrors(view.layer, previewView.layer, 0);
        });
        if (layerHost)
            return layerHost;

        if ([previewView isDescendantOfView:container])
            return previewView.superview;
    }
    return nil;
}



- (void)attachIfPossible {
    UIView *previewView = self.preview.viewIfLoaded;
    if (!previewView.window)
        return;

    // Found once: the walk is not repeated on every frame while the menu opens.
    UIScrollView *list = self.list ?: SPKMessagePreviewFindMessageList(previewView);
    if (!list || list.contentSize.height <= 0)
        return;
    self.list = list;

    UIView *platter = [self platterForPreviewView:previewView];
    if (!platter || CGRectIsEmpty(platter.bounds))
        return;

    self.flipped = SPKMessagePreviewListIsFlipped(list, previewView);

    SPKMessagePreviewScrollProxy *proxy = [[SPKMessagePreviewScrollProxy alloc] initWithFrame:platter.bounds];
    proxy.scroller = self;
    proxy.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    proxy.backgroundColor = UIColor.clearColor;
    proxy.alwaysBounceVertical = YES;
    // A scroll view gives up drags it cannot follow, which would hand sideways
    // drags back to the menu. The proxy draws nothing, so a sideways bounce is
    // invisible, and the direction lock keeps a slanted drag from shifting it.
    proxy.alwaysBounceHorizontal = YES;
    proxy.directionalLockEnabled = YES;
    proxy.showsHorizontalScrollIndicator = NO;
    proxy.showsVerticalScrollIndicator = YES;
    proxy.scrollsToTop = NO;
    proxy.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    proxy.isAccessibilityElement = NO;
    proxy.accessibilityElementsHidden = YES;
    proxy.delegate = self;
    // Only the platter's own frame takes touches, so the menu below and the dimmed
    // background keep working as before.
    proxy.userInteractionEnabled = YES;
    // Where UIKit hosts the preview directly, views above it can refuse touches.
    // The menu discards them on dismissal, so nothing has to be restored.
    for (UIView *view = platter; view; view = view.superview) {
        view.userInteractionEnabled = YES;
        if (SPKMessagePreviewClassHasPrefix(view, @"_UIContextMenuContainer"))
            break;
    }
    // iOS 27 chains scrolling: a scroll view inside the platter finds this
    // interaction and hands it every drag past its own end, which resizes the menu
    // and shrinks the preview. Drags on the preview belong to the preview alone.
    // The platter is discarded with the menu, so nothing has to be put back. The
    // interaction sits on the platter itself on iOS 26+, but further up on older
    // systems (the morphing platter on iOS 16), so the whole chain is searched.
    for (UIView *view = platter; view && ![view isKindOfClass:[UIWindow class]]; view = view.superview) {
        for (id<UIInteraction> interaction in [view.interactions copy]) {
            if (SPKMessagePreviewClassHasPrefix(interaction, @"_UIContextMenuScrollObservation"))
                [view removeInteraction:interaction];
        }
    }
    [platter addSubview:proxy];
    self.proxy = proxy;
    self.platter = platter;
    [self updateOutline];
    // The delegate rule above only applies where UIKit asks for it. Pans the menu
    // added to the views above the preview are made to wait explicitly as well.
    for (UIView *view = platter; view; view = view.superview) {
        for (UIGestureRecognizer *recognizer in view.gestureRecognizers ?: @[]) {
            if ([recognizer isKindOfClass:[UIPanGestureRecognizer class]])
                [recognizer requireGestureRecognizerToFail:proxy.panGestureRecognizer];
        }
        if ([view isKindOfClass:[UIWindow class]])
            break;
    }



    [self syncProxyFromList];
    SPKLog(@"Messages", @"[Sparkle MessagePreview] Scroll attached platter=%@ list=%@ flipped=%d",
           NSStringFromClass(platter.class),
           NSStringFromClass(list.class),
           self.flipped);
}

/// The range the list can scroll through, in its own points.
- (CGFloat)listRange {
    UIScrollView *list = self.list;
    UIEdgeInsets insets = list.adjustedContentInset;
    return MAX(0, list.contentSize.height + insets.top + insets.bottom - CGRectGetHeight(list.bounds));
}

/// Points the platter is drawn at per point of the hidden preview: the portal
/// shows the preview scaled to the platter.
- (CGFloat)scale {
    CGFloat previewHeight = CGRectGetHeight(self.preview.viewIfLoaded.bounds);
    CGFloat proxyHeight = CGRectGetHeight(self.proxy.bounds);
    if (previewHeight <= 0 || proxyHeight <= 0)
        return 1;
    return proxyHeight / previewHeight;
}

/// Distance from the list's natural start, 0 ... range.
- (CGFloat)listProgress {
    UIScrollView *list = self.list;
    CGFloat minY = -list.adjustedContentInset.top;
    return list.contentOffset.y - minY;
}

- (void)syncProxyFromList {
    UIScrollView *list = self.list;
    SPKMessagePreviewScrollProxy *proxy = self.proxy;
    if (!list || !proxy)
        return;

    CGFloat range = [self listRange];
    CGFloat scaledRange = range * [self scale];
    CGFloat progress = [self listProgress] * [self scale];
    CGFloat proxyY = self.flipped ? scaledRange - progress : progress;

    self.syncing = YES;
    proxy.contentSize = CGSizeMake(CGRectGetWidth(proxy.bounds), CGRectGetHeight(proxy.bounds) + scaledRange);
    proxy.contentOffset = CGPointMake(0, proxyY);
    self.syncing = NO;

    self.lastListOffset = list.contentOffset.y;
    self.lastListRange = range;
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (self.syncing || scrollView != self.proxy)
        return;
    UIScrollView *list = self.list;
    if (!list)
        return;

    if (fabs([self listRange] - self.lastListRange) > 0.5) {
        // The list grew since the last frame: keep its position, and let the next
        // drag event move on from there.
        [self syncProxyFromList];
        return;
    }

    CGFloat scale = [self scale];
    CGFloat scaledRange = [self listRange] * scale;
    CGFloat proxyY = scrollView.contentOffset.y;
    CGFloat progress = (self.flipped ? scaledRange - proxyY : proxyY) / scale;
    // Out-of-range values are kept on purpose: the list bounces with the proxy.
    list.contentOffset = CGPointMake(list.contentOffset.x, progress - list.adjustedContentInset.top);
    self.lastListOffset = list.contentOffset.y;
    self.lastListRange = [self listRange];
    [self loadOlderMessagesIfNeeded];
}

/// Reads a stored Swift property that holds an object. Such properties have no
/// accessor, but the runtime still lists them as ivars under their own name.
static id SPKMessagePreviewObjectIvar(id object, const char *name) {
    Ivar ivar = object ? class_getInstanceVariable(object_getClass(object), name) : NULL;
    if (!ivar)
        return nil;
    void *raw = *(void **)((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar));
    return (__bridge id)raw;
}

/// Only a drag in the open chat makes Instagram fetch older messages, and the list
/// here is moved by code. Within a screen of the oldest loaded message the next
/// page is asked for directly. A request is not repeated until the list has grown,
/// or for a few seconds when it did not (the start of the chat, or no connection).
/// The list's data source, which knows whether older messages exist and fetches
/// them.
- (id)pagingDataSource {
    UICollectionView *collection = (UICollectionView *)self.list;
    id adapter = [collection respondsToSelector:@selector(dataSource)] ? collection.dataSource : nil;
    return [adapter respondsToSelector:@selector(dataSource)] ? ((id (*)(id, SEL))objc_msgSend)(adapter, @selector(dataSource)) : nil;
}

- (BOOL)hasOlderMessages {
    id dataSource = [self pagingDataSource];
    if (![dataSource respondsToSelector:@selector(hasPreviousMessages)])
        return YES;
    return ((BOOL (*)(id, SEL))objc_msgSend)(dataSource, @selector(hasPreviousMessages));
}

- (CGFloat)distanceToOldest {
    CGFloat range = [self listRange];
    CGFloat progress = [self listProgress];
    return self.flipped ? range - progress : progress;
}

/// The server id of the message in the middle of the preview, or nil while the
/// preview is at the newest messages, where a chat opens anyway. The middle is where
/// Instagram puts a message it opens a chat at.
- (NSString *)scrolledToMessageId {
    UICollectionView *list = (UICollectionView *)self.list;
    SEL objectSelector = NSSelectorFromString(@"objectAtSection:");
    if (![list isKindOfClass:[UICollectionView class]] || ![(id)list.dataSource respondsToSelector:objectSelector])
        return nil;
    CGFloat height = CGRectGetHeight(list.bounds);
    if ([self listRange] - [self distanceToOldest] < height * 0.5)
        return nil;

    CGFloat middle = list.contentOffset.y + height * 0.5;
    NSString *closestId = nil;
    CGFloat closestDistance = CGFLOAT_MAX;
    for (NSIndexPath *indexPath in list.indexPathsForVisibleItems) {
        CGRect frame = [list layoutAttributesForItemAtIndexPath:indexPath].frame;
        CGFloat distance = MAX(0, MAX(CGRectGetMinY(frame) - middle, middle - CGRectGetMaxY(frame)));
        if (CGRectIsEmpty(frame) || distance >= closestDistance)
            continue;
        // Date headers and separators have no message behind them, and a message
        // still being sent has no server id.
        id item = ((id (*)(id, SEL, NSInteger))objc_msgSend)(list.dataSource, objectSelector, indexPath.section);
        NSString *serverId = nil;
        @try {
            serverId = [item valueForKeyPath:@"messageMetadata.key.serverId"];
        } @catch (__unused NSException *exception) {
        }
        if (![serverId isKindOfClass:[NSString class]] || serverId.length == 0)
            continue;
        closestId = serverId;
        closestDistance = distance;
    }
    return closestId;
}

- (void)loadOlderMessagesIfNeeded {
    UIScrollView *list = self.list;
    if (!list || ![SPKUtils getBoolPref:kSPKMessagePreviewLoadOlderKey])
        return;
    if (!self.pagingResolved) {
        self.pagingResolved = YES;
        for (UIResponder *responder = list.nextResponder; responder; responder = responder.nextResponder) {
            if ([responder respondsToSelector:@selector(loadPreviousMessages)]) {
                self.pagingTarget = (id<SPKMessagePreviewPaging>)responder;
                break;
            }
        }
        if (!self.pagingTarget)
            SPKLog(@"Messages", @"[Sparkle MessagePreview] No paging target; older messages will not load");
    }
    id<SPKMessagePreviewPaging> target = self.pagingTarget;
    if (!target)
        return;

    CGFloat range = [self listRange];
    if ([self distanceToOldest] > CGRectGetHeight(list.bounds))
        return;

    // Instagram knows when the chat's first message is loaded; nothing is asked for
    // past it.
    id dataSource = [self pagingDataSource];
    if (![self hasOlderMessages])
        return;

    CFTimeInterval now = CACurrentMediaTime();
    BOOL grewSinceRequest = fabs(range - self.pagingRequestRange) > 0.5;
    if (self.pagingRequestTime > 0 && !grewSinceRequest && now - self.pagingRequestTime < 3.0)
        return;
    if (self.pagingRequestTime > 0 && grewSinceRequest && now - self.pagingRequestTime < 0.3)
        return;
    self.pagingRequestRange = range;
    self.pagingRequestTime = now;
    self.pagingInFlight = YES;
    SPKLog(@"Messages", @"[Sparkle MessagePreview] Loading older messages (list height %.0f)", range);
    @try {
        // The controller passes the request on to the chat screen around it, which
        // the preview does not have. Its data source does the fetching, given the
        // controller's own load logger.
        id logger = SPKMessagePreviewObjectIvar(target, "tailLoadLogger");
        SEL loadSelector = NSSelectorFromString(@"loadPreviousMessagesWithTailLoadLogger:");
        if (logger && [logger isKindOfClass:NSClassFromString(@"IGPerformanceTailLoadLogger")] && [dataSource respondsToSelector:loadSelector]) {
            ((void (*)(id, SEL, id))objc_msgSend)(dataSource, loadSelector, logger);
        } else {
            SPKLog(@"Messages", @"[Sparkle MessagePreview] No data source pager (logger=%@ dataSource=%@); asking the list controller",
                   NSStringFromClass([logger class]), NSStringFromClass([dataSource class]));
            if ([(id)target respondsToSelector:@selector(loadPreviousMessages)])
                [target loadPreviousMessages];
            else
                self.pagingTarget = nil;
        }
    } @catch (NSException *exception) {
        SPKLog(@"Messages", @"[Sparkle MessagePreview] Loading older messages failed: %@", exception.reason);
        self.pagingTarget = nil;
    }
}

/// Instagram loads older messages and inserts rows while the preview is open,
/// often because of the very scroll that reached the end. Whenever the list moves
/// or grows on its own, the proxy is re-based on it at once, mid-drag included:
/// mapping a drag against a range that grew underneath it would jump over the
/// whole new batch.
- (void)followList {
    UIScrollView *list = self.list;
    SPKMessagePreviewScrollProxy *proxy = self.proxy;
    if (!list || !proxy) {
        [self stop];
        return;
    }
    CGFloat range = [self listRange];
    if (fabs(range - self.lastListRange) > 0.5 || fabs(list.contentOffset.y - self.lastListOffset) > 0.5)
        [self syncProxyFromList];
    [self updateLoadingView];
}

/// A spinner at the top of the preview while a page of older messages is on its
/// way and the oldest loaded message is close. It ends when the page arrives,
/// when Instagram reports the start of the chat, or after a few seconds without
/// an answer.
- (void)updateLoadingView {
    if (self.pagingInFlight) {
        BOOL arrived = fabs([self listRange] - self.pagingRequestRange) > 0.5;
        BOOL timedOut = CACurrentMediaTime() - self.pagingRequestTime > 6.0;
        if (arrived || timedOut || ![self hasOlderMessages])
            self.pagingInFlight = NO;
    }
    UIScrollView *list = self.list;
    BOOL show = self.pagingInFlight && list && [self distanceToOldest] < CGRectGetHeight(list.bounds) * 0.4;
    if (!show && !self.loadingView)
        return;

    UIView *platter = self.platter;
    if (!self.loadingView && platter) {
        UIVisualEffectView *badge = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
        badge.frame = CGRectMake(0, 0, 32, 32);
        badge.layer.cornerRadius = 16;
        badge.clipsToBounds = YES;
        badge.userInteractionEnabled = NO;
        badge.alpha = 0;
        UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        spinner.center = CGPointMake(16, 16);
        [spinner startAnimating];
        [badge.contentView addSubview:spinner];
        [platter addSubview:badge];
        self.loadingView = badge;
    }
    UIView *badge = self.loadingView;
    CGPoint center = CGPointMake(CGRectGetMidX(platter.bounds), 14 + 16);
    if (!CGPointEqualToPoint(badge.center, center))
        badge.center = center;
    CGFloat alpha = show ? 1 : 0;
    if (fabs(badge.alpha - alpha) > 0.01 && ![badge.layer animationForKey:@"opacity"])
        [UIView animateWithDuration:0.2 animations:^{
            badge.alpha = alpha;
        }];
}

- (void)dealloc {
    [_displayLink invalidate];
}

@end

static void SPKMessagePreviewDecorate(UIViewController *preview) {
    // Both options belong to the chat preview and are hidden while it is off.
    if (![SPKUtils getBoolPref:@"msgs_chat_preview"])
        return;
    CGFloat factor = SPKMessagePreviewHeightFactor();
    BOOL scroll = [SPKUtils getBoolPref:kSPKMessagePreviewScrollKey];
    if (factor <= 0 && !scroll)
        return;

    CGFloat desiredHeight = 0;
    if (factor > 0) {
        UIWindow *window = SPKMessagePreviewActiveWindow();
        CGFloat windowHeight = window ? CGRectGetHeight(window.bounds) : CGRectGetHeight(UIScreen.mainScreen.bounds);
        desiredHeight = round(windowHeight * factor);
        // Load first: a controller may set its own size while loading.
        [preview loadViewIfNeeded];
        preview.preferredContentSize = CGSizeMake(preview.preferredContentSize.width, desiredHeight);
    }

    SPKMessagePreviewScroller *previous = objc_getAssociatedObject(preview, kSPKMessagePreviewScrollerKey);
    [previous stop];

    // The scroller also keeps the chosen height applied while the menu opens.
    if (!scroll && desiredHeight <= 0)
        return;
    SPKMessagePreviewScroller *scroller = [SPKMessagePreviewScroller new];
    objc_setAssociatedObject(preview, kSPKMessagePreviewScrollerKey, scroller, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (scroll) {
        [scroller startWithPreview:preview desiredHeight:desiredHeight];
    } else {
        scroller.preview = preview;
        scroller.desiredHeight = desiredHeight;
        scroller.searchDeadline = CACurrentMediaTime() + 1.0;
        scroller.displayLink = [CADisplayLink displayLinkWithTarget:scroller selector:@selector(tickSizeOnly)];
        [scroller.displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}


void SPKInstallChatPreviewScrollHooksIfNeeded(void) {
    // Chat Preview is not available on 410, so the inbox menu is left untouched there.
    if (!SPKPrefIsAvailable(@"msgs_chat_preview"))
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKDirectInboxMenuSetPreviewDecorator(^(UIViewController *preview, SPKDirectThreadContext *context) {
            (void)context;
            SPKMessagePreviewDecorate(preview);
        });
        SPKDirectInboxMenuSetPreviewCommitHandler(^(UIViewController *preview, NSString *threadId) {
            SPKMessagePreviewScroller *scroller = objc_getAssociatedObject(preview, kSPKMessagePreviewScrollerKey);
            SPKChatPreviewOpenThreadAtMessage(threadId, [scroller scrolledToMessageId]);
        });
        SPKDirectInboxMenuInstallHooksIfNeeded();
    });
}
