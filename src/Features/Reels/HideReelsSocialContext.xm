#import "HideReelsSocialContext.h"
#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import <objc/runtime.h>

NSNotificationName const SPKHideReelsSocialContextDidChangeNotification = @"SPKHideReelsSocialContextDidChangeNotification";

static const void *kSPKSocialContextHiddenBySparkleKey = &kSPKSocialContextHiddenBySparkleKey;
static NSHashTable<UIView *> *sSPKSocialContextButtons;

static inline BOOL SPKHideReelsSocialContextEnabled(void) {
    return [SPKUtils getBoolPref:@"reels_hide_social_context"];
}

static void SPKTrackSocialContextButton(UIView *button) {
    if (!sSPKSocialContextButtons)
        sSPKSocialContextButtons = [NSHashTable weakObjectsHashTable];
    [sSPKSocialContextButtons addObject:button];
}

// The overlay measures the caption stack when it lays itself out, so after the line changes
// visibility every container up to the cell has to measure again. Doing it only on the
// transition keeps steady-state scrolling free of extra layout passes.
static void SPKRelayoutSocialContextContainers(UIView *button) {
    [button invalidateIntrinsicContentSize];
    UIView *top = nil;
    for (UIView *view = button.superview; view; view = view.superview) {
        [view setNeedsLayout];
        top = view;
        if ([view isKindOfClass:[UICollectionViewCell class]])
            break;
    }
    [top layoutIfNeeded];
}

// Returns YES when the hidden state changed and the containers need a relayout.
static BOOL SPKApplySocialContextVisibility(UIView *button) {
    BOOL hiddenBySparkle = objc_getAssociatedObject(button, kSPKSocialContextHiddenBySparkleKey) != nil;
    if (SPKHideReelsSocialContextEnabled()) {
        button.hidden = YES;
        if (hiddenBySparkle)
            return NO;
        objc_setAssociatedObject(button, kSPKSocialContextHiddenBySparkleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return YES;
    }
    if (!hiddenBySparkle)
        return NO;
    // Turned off in settings: hand the button back once, IG decides from here.
    objc_setAssociatedObject(button, kSPKSocialContextHiddenBySparkleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    button.hidden = NO;
    return YES;
}

// The activity line under a reel caption ("liked by", "followed by", "reposted by",
// "tagged by" and friends) is one button that the Swift overlay owns and lays out.
// Reporting a zero size lets the overlay close the gap; keeping it hidden covers the
// entrance animations that fade the facepile and text back in on timers.
%group SPKHideReelsSocialContextHooks

%hook IGSundialSocialContextButton
- (CGSize)sizeThatFits:(CGSize)size {
    SPKTrackSocialContextButton(self);
    if (SPKHideReelsSocialContextEnabled())
        return CGSizeZero;
    return %orig;
}

- (CGSize)intrinsicContentSize {
    if (SPKHideReelsSocialContextEnabled())
        return CGSizeZero;
    return %orig;
}

- (void)setHidden:(BOOL)hidden {
    %orig(hidden || SPKHideReelsSocialContextEnabled());
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window)
        return;
    SPKTrackSocialContextButton(self);
    if (SPKApplySocialContextVisibility(self))
        SPKRelayoutSocialContextContainers(self);
}

- (void)layoutSubviews {
    %orig;
    SPKTrackSocialContextButton(self);
    if (SPKApplySocialContextVisibility(self)) {
        // Defer: relaying out ancestors from inside this pass would recurse into it.
        __weak UIView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIView *button = weakSelf;
            if (button)
                SPKRelayoutSocialContextContainers(button);
        });
    }
}

- (void)revealTextAnimated:(BOOL)animated {
    if (SPKHideReelsSocialContextEnabled())
        return;
    %orig;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (SPKHideReelsSocialContextEnabled())
        return nil;
    return %orig;
}
%end

%end

extern "C" void SPKInstallHideReelsSocialContextHooksIfEnabled(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!objc_getClass("IGSundialSocialContextButton"))
            return;
        %init(SPKHideReelsSocialContextHooks);

        [[NSNotificationCenter defaultCenter] addObserverForName:SPKHideReelsSocialContextDidChangeNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *note) {
                                                          for (UIView *button in sSPKSocialContextButtons.allObjects) {
                                                              if (SPKApplySocialContextVisibility(button))
                                                                  SPKRelayoutSocialContextContainers(button);
                                                          }
                                                      }];
    });
}
