#import "SPKLongformViewer.h"

#import <objc/runtime.h>

#import "../../Utils.h"

Class SPKLongformSurfaceClass(void) {
    return SPKCachedClass("_TtC23IGLongformVideoRedesign31IGLongformSurfaceViewController");
}

Class SPKLongformFooterClass(void) {
    return SPKCachedClass("_TtC22IGLongformVideoOverlay28IGLongformVideoUFIFooterView");
}

Class SPKLongformNavBarClass(void) {
    return SPKCachedClass("_TtC22IGLongformVideoOverlay25IGLongformVideoNavBarView");
}

Class SPKLongformNavBarGroupClass(void) {
    return SPKCachedClass("_TtC22IGLongformVideoOverlay44IGLongformVideoNavBarTrailingButtonGroupView");
}

BOOL SPKLongformViewerIsAvailable(void) {
    return SPKLongformSurfaceClass() != nil && SPKLongformFooterClass() != nil;
}

UIViewController *SPKLongformViewerForView(UIView *view) {
    Class surfaceClass = SPKLongformSurfaceClass();
    if (!surfaceClass)
        return nil;
    UIResponder *responder = view;
    for (NSInteger depth = 0; responder && depth < 60; depth++) {
        if ([responder isKindOfClass:surfaceClass])
            return (UIViewController *)responder;
        responder = responder.nextResponder;
    }
    return nil;
}

id SPKLongformMediaForViewer(UIViewController *viewer) {
    if (!viewer || ![viewer isKindOfClass:SPKLongformSurfaceClass()])
        return nil;
    id media = [SPKUtils getIvarForObj:viewer name:"media"];
    Class mediaClass = SPKCachedClass("IGMedia");
    return mediaClass && [media isKindOfClass:mediaClass] ? media : nil;
}

BOOL SPKLongformBoolIvar(id object, const char *name) {
    Ivar ivar = object ? class_getInstanceVariable(object_getClass(object), name) : NULL;
    if (!ivar)
        return NO;
    return (*((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar)) & 1) != 0;
}
