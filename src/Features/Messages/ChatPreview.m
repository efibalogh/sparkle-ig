#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../../Settings/SPKPreferenceAvailability.h"
#import "../../Shared/Messages/SPKDirectInboxMenu.h"

// Chat Preview: long-pressing a chat in the inbox shows Sparkle's own preview of
// it, built from Instagram's lightweight thread controller with seen updates
// bypassed, so nothing is marked as seen. The inbox menu asks for it before
// Instagram's own preview, and the subscription upsell row is removed while the
// feature is on.
//
// IG 410 lacks the controller initializers used here, so the feature is not
// installed there and its settings are hidden (see SPKPreferenceAvailability).

static inline BOOL SPKChatPreviewEnabled(void) {
    return [SPKUtils getBoolPref:@"msgs_chat_preview"];
}

static UIMenu *SPKMessagePreviewMenuByRemovingUpsell(UIMenu *menu) {
    NSMutableArray<UIMenuElement *> *filteredChildren = [menu.children mutableCopy];
    NSMutableArray<UIAction *> *subtitledActions = [NSMutableArray array];
    for (UIMenuElement *element in menu.children ?: @[]) {
        if ([element isKindOfClass:[UIAction class]] && ((UIAction *)element).subtitle.length > 0)
            [subtitledActions addObject:(UIAction *)element];
    }

    // Instagram does not expose a stable identifier for the subscription row:
    // its identifier is regenerated and its copy is localized. The inbox menu
    // currently gives only that direct action a subtitle. Remove it only while
    // the custom preview is enabled and only when the structure is unambiguous.
    if (subtitledActions.count != 1)
        return menu;

    [filteredChildren removeObjectIdenticalTo:subtitledActions.firstObject];
    return [menu menuByReplacingChildren:filteredChildren];
}

// IG 448 turned bypassSeenStateUpdate from an @objc property into a plain Swift
// stored property, so the setter is gone but the ivar (a one-byte Swift.Bool) is
// still registered with the runtime under its bare name. Without it the preview
// marks the thread seen.
static void SPKMessagePreviewBypassSeenState(id preview) {
    if ([preview respondsToSelector:@selector(setBypassSeenStateUpdate:)]) {
        [preview setBypassSeenStateUpdate:YES];
        return;
    }
    Ivar ivar = class_getInstanceVariable(object_getClass(preview), "bypassSeenStateUpdate");
    if (!ivar) {
        SPKLog(@"Messages", @"[Sparkle MessagePreview] bypassSeenStateUpdate not found; preview may mark the thread seen");
        return;
    }
    *((uint8_t *)(__bridge void *)preview + ivar_getOffset(ivar)) = 1;
}

/// The receipt-free preview controller, or nil to let Instagram build its own.
static id SPKMessagePreviewController(id threadId, id session) {
    if (!SPKChatPreviewEnabled())
        return nil;

    Class previewClass = NSClassFromString(@"_TtC39IGDirectLightweightThreadViewController39IGDirectLightweightThreadViewController");
    if (!previewClass)
        return nil;

    // IG 455 added a thread-theme flag to the only initializer; earlier builds
    // define the three-argument one. Each build has exactly one of the two.
    id preview = nil;
    if ([previewClass instancesRespondToSelector:@selector(initWithUserSession:threadId:shouldApplyThreadTheme:onLoadCompletion:)]) {
        preview = [[previewClass alloc] initWithUserSession:session
                                                   threadId:threadId
                                     shouldApplyThreadTheme:YES
                                           onLoadCompletion:nil];
    } else if ([previewClass instancesRespondToSelector:@selector(initWithUserSession:threadId:onLoadCompletion:)]) {
        preview = [[previewClass alloc] initWithUserSession:session
                                                   threadId:threadId
                                            onLoadCompletion:nil];
    }
    if (!preview)
        return nil;

    if ([preview respondsToSelector:@selector(setShouldHideHeader:)])
        [preview setShouldHideHeader:YES];
    SPKMessagePreviewBypassSeenState(preview);
    if ([preview respondsToSelector:@selector(setShouldSkipScrollToNewMessagesSeparator:)])
        [preview setShouldSkipScrollToNewMessagesSeparator:YES];
    return preview;
}

void SPKInstallChatPreviewHooksIfEnabled(void) {
    if (!SPKPrefIsAvailable(@"msgs_chat_preview"))
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKDirectInboxMenuRegisterTransformer(@"message_preview", 0, ^UIMenu *(SPKDirectThreadContext *context, id viewModel, UIMenu *menu) {
            (void)context;
            (void)viewModel;
            return SPKChatPreviewEnabled() ? SPKMessagePreviewMenuByRemovingUpsell(menu) : menu;
        });
        SPKDirectInboxMenuSetPreviewProvider(^UIViewController *(SPKDirectThreadContext *context) {
            return SPKMessagePreviewController(context.threadId, [SPKUtils activeUserSession]);
        });
        SPKDirectInboxMenuInstallHooksIfNeeded();
    });
}
