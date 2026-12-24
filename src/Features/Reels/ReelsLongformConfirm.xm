#import "../../InstagramHeaders.h"
#import "../../Shared/ActionButton/ActionButtonCore.h"
#import "../../Shared/UI/SPKNotificationCenter.h"
#import "../../Utils.h"
#import "SPKLongformViewer.h"
#import "SPKStrings.h"

// Instagram's double-tap handler only acts on a recognizer that has just ended and
// reads the tap location from it for the heart. By the time the prompt is answered
// the real recognizer has been reset, so the confirmed run gets this stand-in.
@interface SPKLongformEndedTapGesture : UITapGestureRecognizer
- (instancetype)initWithGesture:(UIGestureRecognizer *)gesture;
@end

@implementation SPKLongformEndedTapGesture {
    __weak UIView *_tappedView;
    CGPoint _location;
}

- (instancetype)initWithGesture:(UIGestureRecognizer *)gesture {
    if ((self = [super initWithTarget:nil action:NULL])) {
        _tappedView = gesture.view;
        _location = [gesture locationInView:gesture.view];
    }
    return self;
}

- (UIGestureRecognizerState)state {
    return UIGestureRecognizerStateEnded;
}

- (UIView *)view {
    return _tappedView;
}

- (NSUInteger)numberOfTouches {
    return 1;
}

- (CGPoint)locationInView:(UIView *)view {
    UIView *tappedView = _tappedView;
    return tappedView ? [tappedView convertPoint:_location toView:view] : _location;
}

- (CGPoint)locationOfTouch:(NSUInteger)touchIndex inView:(UIView *)view {
    return [self locationInView:view];
}
@end

// The heart on screen first: Instagram fills it before the media catches up.
static BOOL SPKLongformFooterIsLiked(UIView *footer) {
    id likeButton = [SPKUtils getIvarForObj:footer name:"likeButton"];
    if ([likeButton isKindOfClass:[UIControl class]] && ((UIControl *)likeButton).selected)
        return YES;
    id media = SPKLongformMediaForViewer(SPKLongformViewerForView(footer));
    id liked = SPKObjectForSelector(media, @"hasLiked");
    return [liked respondsToSelector:@selector(boolValue)] && [liked boolValue];
}

static void SPKLongformShowRepostFeedback(void) {
    NSDictionary<NSString *, NSString *> *feedback = SPKConsumePendingRepostFeedback(SPKActionButtonSourceReels);
    if (!feedback)
        return;
    NSString *icon = feedback[@"iconResource"];
    SPKNotify(kSPKNotificationRepost, feedback[@"title"], nil, icon, SPKNotificationToneForIconResource(icon));
}

%group SPKLongformConfirmHooks

%hook IGLongformVideoUFIFooterView
- (void)didTapLike {
    if (![SPKUtils getBoolPref:@"reels_confirm_like"]) {
        %orig;
        return;
    }
    BOOL liked = SPKLongformFooterIsLiked((UIView *)self);
    [SPKUtils showConfirmation:^{
        %orig;
    }
                         title:liked ? SPKL(@"FEED_LIKE_CONFIRM_CONFIRM_REEL_UNLIKE_TEXT") : SPKL(@"FEED_LIKE_CONFIRM_CONFIRM_REEL_LIKE_TEXT")
                       message:liked ? SPKL(@"FEED_LIKE_CONFIRM_UNLIKE_REEL_CONFIRMATION_MESSAGE") : SPKL(@"FEED_LIKE_CONFIRM_LIKE_REEL_CONFIRMATION_MESSAGE")];
}

// Also reached by the action button's Repost, so both ask once.
- (void)didTapRepost {
    if (![SPKUtils getBoolPref:@"reels_confirm_repost"]) {
        %orig;
        SPKLongformShowRepostFeedback();
        return;
    }
    [SPKUtils showConfirmation:^{
        %orig;
        SPKLongformShowRepostFeedback();
    }
                 cancelHandler:^{
                     SPKConsumePendingRepostFeedback(SPKActionButtonSourceReels);
                 }
                         title:SPKL(@"GENERAL_TWEAK_CONFIRM_REEL_REPOST_TEXT")
                       message:SPKL(@"GENERAL_TWEAK_REPOST_REEL_CONFIRMATION_MESSAGE")];
}
%end

%hook IGLongformSurfaceViewController
- (void)handleDoubleTapLike:(UITapGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateEnded || ![SPKUtils getBoolPref:@"reels_confirm_double_tap_like"]) {
        %orig;
        return;
    }
    SPKLongformEndedTapGesture *ended = [[SPKLongformEndedTapGesture alloc] initWithGesture:gesture];
    [SPKUtils showConfirmation:^{
        %orig(ended);
    }
                         title:SPKL(@"FEED_LIKE_CONFIRM_CONFIRM_REEL_LIKE_TEXT")
                       message:SPKL(@"FEED_LIKE_CONFIRM_LIKE_REEL_CONFIRMATION_MESSAGE")];
}
%end

%end

extern "C" void SPKInstallLongformConfirmHooksIfNeeded(void) {
    if (!SPKLongformViewerIsAvailable())
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKLongformConfirmHooks,
                       IGLongformVideoUFIFooterView = SPKLongformFooterClass(),
                       IGLongformSurfaceViewController = SPKLongformSurfaceClass());
    });
}
