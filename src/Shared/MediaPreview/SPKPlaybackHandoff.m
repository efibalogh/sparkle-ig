#import "SPKPlaybackHandoff.h"
#import "../../Utils.h"
#import <objc/message.h>
#import <objc/runtime.h>

static const NSUInteger kSPKPlaybackHandoffMaxVisitedViews = 600;

BOOL SPKExpandedVideoResumeEnabled(void) {
    return [SPKUtils getBoolPref:@"feed_expanded_vid_resume"];
}

// Instagram's clocks are `double` on most players but an NSNumber on some Swift
// ones, so the return type is read from the method signature before calling.
static BOOL SPKPlaybackReadClock(id object, NSString *selectorName, NSTimeInterval *outTime) {
    SEL selector = NSSelectorFromString(selectorName);
    if (!object || ![object respondsToSelector:selector])
        return NO;
    NSMethodSignature *signature = [object methodSignatureForSelector:selector];
    if (!signature || signature.numberOfArguments != 2)
        return NO;

    const char *returnType = signature.methodReturnType;
    double value = -1;
    if (strcmp(returnType, @encode(double)) == 0) {
        value = ((double (*)(id, SEL))objc_msgSend)(object, selector);
    } else if (strcmp(returnType, @encode(float)) == 0) {
        value = ((float (*)(id, SEL))objc_msgSend)(object, selector);
    } else if (returnType[0] == _C_ID) {
        id boxed = ((id (*)(id, SEL))objc_msgSend)(object, selector);
        if (![boxed isKindOfClass:[NSNumber class]])
            return NO;
        value = [(NSNumber *)boxed doubleValue];
    } else {
        return NO;
    }

    if (isnan(value) || isinf(value) || value < 0)
        return NO;
    *outTime = value;
    return YES;
}

static id SPKPlaybackObjectForSelector(id object, NSString *selectorName) {
    SEL selector = NSSelectorFromString(selectorName);
    if (!object || ![object respondsToSelector:selector])
        return nil;
    NSMethodSignature *signature = [object methodSignatureForSelector:selector];
    if (!signature || signature.numberOfArguments != 2 || signature.methodReturnType[0] != _C_ID)
        return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

// The tree search reaches arbitrary views, so only object-typed ivars are read.
static id SPKPlaybackObjectIvar(id object, const char *name) {
    if (!object)
        return nil;
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    if (!ivar)
        return nil;
    const char *encoding = ivar_getTypeEncoding(ivar);
    if (!encoding || encoding[0] != _C_ID)
        return nil;
    return object_getIvar(object, ivar);
}

static BOOL SPKPlaybackIsSwiftVideoView(id object) {
    static Class videoViewClass;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        videoViewClass = NSClassFromString(@"_TtC11IGVideoView11IGVideoView");
    });
    return videoViewClass && [object isKindOfClass:videoViewClass];
}

static BOOL SPKPlaybackReadObjectClock(id object, NSTimeInterval *outTime) {
    return SPKPlaybackReadClock(object, @"currentPlaybackTime", outTime) ||
           SPKPlaybackReadClock(object, @"currentTime", outTime);
}

NSTimeInterval SPKPlaybackTimeFromObject(id object) {
    if (!object)
        return -1;

    NSTimeInterval time = -1;
    // Reels cells (457 and later) and feed clip cells carry the clock themselves.
    if (SPKPlaybackReadObjectClock(object, &time))
        return time;

    // Feed videos: IGFeedItemVideoView keeps an IGVideoPlaybackController.
    id playbackController = SPKPlaybackObjectIvar(object, "_playbackController");
    if (SPKPlaybackReadObjectClock(playbackController, &time))
        return time;

    // Swift feed cells (IGModernFeedVideoCell, also used by profile posts) play
    // through the Swift IGVideoView, whose clock is on its playbackStatus snapshot.
    if (SPKPlaybackIsSwiftVideoView(object)) {
        id status = SPKPlaybackObjectForSelector(object, @"playbackStatus");
        if (SPKPlaybackReadClock(status, @"currentTime", &time))
            return time;
    }

    return -1;
}

NSTimeInterval SPKPlaybackTimeFromReelsVideoCell(id cell) {
    NSTimeInterval time = SPKPlaybackTimeFromObject(cell);
    if (time >= 0)
        return time;
    // 410 keeps the clock on the cell's video view. Only asked of a known reels
    // cell: a `videoView` getter elsewhere may build a view lazily.
    id videoView = SPKPlaybackObjectForSelector(cell, @"videoView");
    if (videoView && videoView != cell && SPKPlaybackReadObjectClock(videoView, &time))
        return time;
    return -1;
}

NSTimeInterval SPKPlaybackDurationFromReelsVideoCell(id cell) {
    NSTimeInterval duration = -1;
    id videoView = SPKPlaybackObjectForSelector(cell, @"videoView");
    return SPKPlaybackReadClock(videoView, @"totalPlaybackTime", &duration) && duration > 0 ? duration : -1;
}

static CGFloat SPKPlaybackVisibleArea(UIView *view) {
    UIWindow *window = view.window;
    if (!window || view.hidden || view.alpha <= 0.01)
        return 0;
    CGRect frame = [view convertRect:view.bounds toView:window];
    CGRect visible = CGRectIntersection(frame, window.bounds);
    if (CGRectIsNull(visible) || CGRectIsEmpty(visible))
        return 0;
    return CGRectGetWidth(visible) * CGRectGetHeight(visible);
}

NSTimeInterval SPKPlaybackTimeInViewTree(UIView *root, CGFloat *outVisibleArea, UIView **outPlayerView) {
    if (outVisibleArea)
        *outVisibleArea = 0;
    if (outPlayerView)
        *outPlayerView = nil;
    if (!root)
        return -1;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger cursor = 0;
    NSTimeInterval bestTime = -1;
    CGFloat bestArea = 0;
    UIView *bestView = nil;
    while (cursor < queue.count && cursor < kSPKPlaybackHandoffMaxVisitedViews) {
        UIView *view = queue[cursor++];
        NSTimeInterval time = SPKPlaybackTimeFromObject(view);
        if (time >= 0) {
            CGFloat area = SPKPlaybackVisibleArea(view);
            if (area > bestArea) {
                bestArea = area;
                bestTime = time;
                bestView = view;
            }
            // A player's own subviews belong to the same clock.
            continue;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    if (outVisibleArea)
        *outVisibleArea = bestArea;
    if (outPlayerView)
        *outPlayerView = bestView;
    return bestTime;
}

NSTimeInterval SPKPlaybackStatusTime(UIView *playerView) {
    if (!SPKPlaybackIsSwiftVideoView(playerView))
        return -1;
    NSTimeInterval time = -1;
    id status = SPKPlaybackObjectForSelector(playerView, @"playbackStatus");
    return SPKPlaybackReadClock(status, @"currentTime", &time) ? time : -1;
}

BOOL SPKPlaybackSeekPlayerView(UIView *playerView, NSTimeInterval time) {
    SEL seek = NSSelectorFromString(@"seekTo:trigger:");
    if (!SPKPlaybackIsSwiftVideoView(playerView) || ![playerView respondsToSelector:seek] || time < 0)
        return NO;
    NSMethodSignature *signature = [playerView methodSignatureForSelector:seek];
    if (signature.numberOfArguments != 4 ||
        strcmp([signature getArgumentTypeAtIndex:2], @encode(double)) != 0 ||
        strcmp([signature getArgumentTypeAtIndex:3], @encode(long long)) != 0) {
        return NO;
    }
    ((void (*)(id, SEL, double, long long))objc_msgSend)(playerView, seek, time, 0);
    return YES;
}

SPKPlaybackReturnHandler SPKPlaybackReturnHandlerForPlayerView(UIView *playerView) {
    if (!playerView)
        return nil;
    __weak UIView *weakPlayerView = playerView;
    return [^(NSTimeInterval time, BOOL settled) {
        UIView *strongPlayerView = weakPlayerView;
        NSTimeInterval now = SPKPlaybackStatusTime(strongPlayerView);
        // Already moved when the close started: seeking again would only reload
        // the few frames the viewer played on during its dismissal.
        if (settled && now >= 0 && fabs(now - time) <= 0.75)
            return;
        SPKPlaybackSeekPlayerView(strongPlayerView, time);
    } copy];
}

// Both seeks take (double time, BOOL precise, long long trigger, ...); the cell's adds
// an isSeekingOnTap BOOL before the completion handler.
static BOOL SPKPlaybackSeekSignatureMatches(id object, SEL selector, NSUInteger argumentCount) {
    if (!object || ![object respondsToSelector:selector])
        return NO;
    NSMethodSignature *signature = [object methodSignatureForSelector:selector];
    if (!signature || signature.numberOfArguments != argumentCount)
        return NO;
    const char *last = [signature getArgumentTypeAtIndex:argumentCount - 1];
    return strcmp([signature getArgumentTypeAtIndex:2], @encode(double)) == 0 &&
           strcmp([signature getArgumentTypeAtIndex:4], @encode(long long)) == 0 &&
           last[0] == _C_ID;
}

BOOL SPKPlaybackSeekReelsVideoCell(id cell, NSTimeInterval time, BOOL precise) {
    if (!cell || time < 0)
        return NO;
    // The handler's arguments differ between versions and are not needed, but
    // Instagram calls it unconditionally, so it must not be nil.
    id handler = ^{
    };
    SEL cellSeek = NSSelectorFromString(@"seekToTime:preciseTime:trigger:isSeekingOnTap:completionHandler:");
    if (SPKPlaybackSeekSignatureMatches(cell, cellSeek, 7)) {
        ((void (*)(id, SEL, double, BOOL, long long, BOOL, id))objc_msgSend)(cell, cellSeek, time, precise, 0, NO, handler);
        return YES;
    }
    SEL viewSeek = NSSelectorFromString(@"seekToTime:preciseTime:trigger:completionHandler:");
    id videoView = SPKPlaybackObjectForSelector(cell, @"videoView");
    if (videoView && SPKPlaybackSeekSignatureMatches(videoView, viewSeek, 6)) {
        ((void (*)(id, SEL, double, BOOL, long long, id))objc_msgSend)(videoView, viewSeek, time, precise, 0, handler);
        return YES;
    }
    return NO;
}
