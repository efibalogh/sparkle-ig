#import <objc/runtime.h>

#import "../../InstagramHeaders.h"
#import "../../Shared/ActionButton/ActionButtonCore.h"
#import "../../Shared/ActionButton/SPKActionButtonConfiguration.h"
#import "../../Shared/MediaPreview/SPKPlaybackHandoff.h"
#import "../../Utils.h"
#import "SPKLongformViewer.h"

static NSInteger const kSPKLongformFooterButtonTag = 921347;
static CGFloat const kSPKLongformButtonSize = 44.0;
static const void *kSPKLongformButtonMediaKey = &kSPKLongformButtonMediaKey;
static const void *kSPKLongformSlotKey = &kSPKLongformSlotKey;

// MARK: - Ivars

static UIView *SPKLongformViewIvar(id object, const char *name) {
    id value = object ? [SPKUtils getIvarForObj:object name:name] : nil;
    return [value isKindOfClass:[UIView class]] ? value : nil;
}

static CGRect SPKLongformFrameInView(UIView *view, UIView *target) {
    return view.superview ? [target convertRect:view.frame fromView:view.superview] : CGRectNull;
}

// MARK: - Repost

// The footer drives Instagram's repost.
static UIView *SPKLongformRepostTarget(SPKActionButtonContext *context) {
    UIView *footer = context.view;
    if (![footer respondsToSelector:@selector(didTapRepost)])
        return nil;
    // Without a visible repost button the row offers no repost for this video.
    UIView *repostButton = SPKLongformViewIvar(footer, "repostButton");
    return repostButton && !repostButton.hidden ? footer : nil;
}

// MARK: - Context

static SPKActionButtonContext *SPKLongformActionContext(UIView *host, UIViewController *viewer) {
    SPKActionButtonContext *context = [[SPKActionButtonContext alloc] init];
    context.source = SPKActionButtonSourceReels;
    context.usesInlineIcon = YES;
    // One button stays on the row while the video's media fills in.
    context.defersMenu = YES;
    context.view = host;
    context.controller = viewer;
    context.settingsTitle = SPKActionButtonTopicTitleForSource(SPKActionButtonSourceReels);
    context.supportedActions = SPKActionButtonSupportedActionsForSource(SPKActionButtonSourceReels);
    // Read when an action runs, so a viewer that moved on to another video is never
    // acted on with the previous one.
    context.mediaResolver = ^id(SPKActionButtonContext *resolvedContext) {
        return SPKLongformMediaForViewer(resolvedContext.controller);
    };
    context.captionResolver = ^NSString *(SPKActionButtonContext *resolvedContext, id media, NSArray *entries, NSInteger currentIndex) {
        return SPKCaptionFromMediaObject(media);
    };
    context.repostHandler = ^BOOL(SPKActionButtonContext *resolvedContext) {
        IGLongformVideoUFIFooterView *footer = (IGLongformVideoUFIFooterView *)SPKLongformRepostTarget(resolvedContext);
        if (!footer)
            return NO;
        [footer didTapRepost];
        return YES;
    };
    context.visibilityResolver = ^BOOL(SPKActionButtonContext *resolvedContext, NSString *identifier, id media, NSArray *entries, NSInteger currentIndex) {
        if ([identifier isEqualToString:kSPKActionRepost])
            return SPKLongformRepostTarget(resolvedContext) != nil;
        return YES;
    };
    context.playbackTimeResolver = ^NSTimeInterval(SPKActionButtonContext *resolvedContext) {
        return SPKPlaybackTimeInViewTree(resolvedContext.controller.viewIfLoaded, NULL, NULL);
    };
    context.playbackReturnResolver = ^(SPKActionButtonContext *resolvedContext) {
        UIView *playerView = nil;
        SPKPlaybackTimeInViewTree(resolvedContext.controller.viewIfLoaded, NULL, &playerView);
        return SPKPlaybackReturnHandlerForPlayerView(playerView);
    };
    return context;
}

// MARK: - Placement

static UIButton *SPKLongformExistingButton(UIView *host, NSInteger tag) {
    for (UIView *subview in host.subviews) {
        if (subview.tag == tag && [subview isKindOfClass:[UIButton class]])
            return (UIButton *)subview;
    }
    return nil;
}

// Shows the button at `frame`, or removes it when `frame` is null: a hidden one would
// be shown again when the action configuration changes. Runs on every
// layout pass of the host, so an unchanged video only updates the frame.
static void SPKLongformPlaceButton(UIView *host, NSInteger tag, CGRect frame) {
    UIButton *button = SPKLongformExistingButton(host, tag);
    if (![SPKUtils getBoolPref:@"reels_action_btn"] || ![SPKUtils getBoolPref:@"reels_longform_action_btn"]) {
        [button removeFromSuperview];
        return;
    }

    UIViewController *viewer = CGRectIsNull(frame) ? nil : SPKLongformViewerForView(host);
    id media = SPKLongformMediaForViewer(viewer);
    if (!media) {
        [button removeFromSuperview];
        return;
    }

    // UIKit is animating a stand-in for the button; writing to it now breaks the morph.
    if (SPKActionButtonMenuIsTransitioning(button))
        return;

    if (!button || objc_getAssociatedObject(button, kSPKLongformButtonMediaKey) != media) {
        button = button ?: SPKActionButtonWithTag(host, tag);
        SPKConfigureActionButton(button, SPKLongformActionContext(host, viewer));
        SPKApplyButtonStyle(button, SPKActionButtonSourceInstants);
        // This button sits low enough for its menu to open upward, which UIKit answers by
        // reversing the rows. Keep the configured order, as on a reel.
        if (@available(iOS 16.0, *))
            button.preferredMenuElementOrder = UIContextMenuConfigurationElementOrderFixed;
        objc_setAssociatedObject(button, kSPKLongformButtonMediaKey, media, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!CGRectEqualToRect(button.frame, frame))
        button.frame = frame;
}

// The slot beside Save, on the side facing the other buttons. It is never moved for a
// long count: deciding that from a row still being laid out made the button jump around.
static CGRect SPKLongformFooterButtonFrame(UIView *footer) {
    UIView *saveButton = SPKLongformViewIvar(footer, "saveButton");
    UIView *likeButton = SPKLongformViewIvar(footer, "likeButton");
    if (!saveButton || saveButton.hidden || ![saveButton isDescendantOfView:footer] || ![likeButton isDescendantOfView:footer])
        return CGRectNull;
    CGRect saveFrame = SPKLongformFrameInView(saveButton, footer);
    CGRect likeFrame = SPKLongformFrameInView(likeButton, footer);
    if (CGRectIsEmpty(saveFrame) || CGRectIsEmpty(likeFrame))
        return CGRectNull;

    // Read from the laid out row, so right-to-left needs no separate path.
    CGFloat towardsLike = CGRectGetMidX(likeFrame) < CGRectGetMidX(saveFrame) ? -1.0 : 1.0;
    CGFloat centerX = CGRectGetMidX(saveFrame) + towardsLike * kSPKLongformButtonSize;
    return CGRectMake(centerX - kSPKLongformButtonSize / 2.0,
                      CGRectGetMidY(saveFrame) - kSPKLongformButtonSize / 2.0,
                      kSPKLongformButtonSize,
                      kSPKLongformButtonSize);
}

static void SPKLongformLogSlot(UIView *footer, CGRect frame) {
    NSString *slot = NSStringFromCGRect(frame);
    if ([objc_getAssociatedObject(footer, kSPKLongformSlotKey) isEqualToString:slot])
        return;
    objc_setAssociatedObject(footer, kSPKLongformSlotKey, slot, OBJC_ASSOCIATION_COPY_NONATOMIC);
    SPKLog(@"ActionButton", @"Long-form footer bounds=%@ slot=%@", NSStringFromCGRect(footer.bounds), slot);
}

static void SPKLongformUpdateFooter(UIView *footer) {
    // The slot is measured again once the menu has closed.
    if (SPKActionButtonMenuIsTransitioning(SPKLongformExistingButton(footer, kSPKLongformFooterButtonTag)))
        return;
    CGRect frame = SPKLongformFooterButtonFrame(footer);
    SPKLongformLogSlot(footer, frame);
    SPKLongformPlaceButton(footer, kSPKLongformFooterButtonTag, frame);
}

// MARK: - Hooks

%group SPKLongformActionButtonHooks

%hook IGLongformVideoUFIFooterView
- (void)layoutSubviews {
    %orig;
    SPKLongformUpdateFooter((UIView *)self);
}

// The first layout can run before the row is attached to its viewer.
- (void)willMoveToWindow:(UIWindow *)window {
    %orig;
    if (window)
        [(UIView *)self setNeedsLayout];
}
%end

%end

extern "C" void SPKInstallLongformActionButtonHooksIfNeeded(void) {
    Class footerClass = SPKLongformFooterClass();
    if (!SPKLongformViewerIsAvailable())
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKLongformActionButtonHooks, IGLongformVideoUFIFooterView = footerClass);
    });
}
