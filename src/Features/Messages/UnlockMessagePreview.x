#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../../Shared/Messages/SPKDirectInboxMenu.h"
#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"
#import <objc/runtime.h>

// "Message Preview" (peek a DM thread from the inbox without sending read receipts)
// is an Instagram Plus feature. Overriding these classes allows unlocking it.
//
// These classes are Swift; their runtime names are the mangled _TtC form and do
// not exist on IG 410 (iOS 15) where Instagram Plus is absent, so %hook binds
// nothing there.

static inline BOOL SPKUnlockMessagePreviewEnabled(void) {
    return [SPKUtils getBoolPref:@"msgs_unlock_preview"];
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
    if (!SPKUnlockMessagePreviewEnabled())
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

%group SPKUnlockMessagePreviewHooks

%hook _TtC29IGConsumerSubsDirectChatPeeks35IGDirectInboxChatPeekPreviewHandler

- (id)previewViewControllerForThreadId:(id)threadId userSession:(id)session containerWidth:(double)width {
    return SPKMessagePreviewController(threadId, session) ?: %orig;
}

// IG 452 added a trailing experience argument. Each build defines only one of the
// two selectors, so the other hook binds nothing.
- (id)previewViewControllerForThreadId:(id)threadId userSession:(id)session containerWidth:(double)width experience:(id)experience {
    return SPKMessagePreviewController(threadId, session) ?: %orig;
}

%end

// Demangled: IGConsumerSubsDirectChatPeeks.IGConsumerSubsDirectChatPeekEligibility
%hook _TtC29IGConsumerSubsDirectChatPeeks39IGConsumerSubsDirectChatPeekEligibility

+ (BOOL)isChatPeekFeatureEligibleWithLauncherSet:(id)set consumerSubsService:(id)service {
    if (SPKUnlockMessagePreviewEnabled()) {
        return YES;
    }
    return %orig;
}

// IG 453 replaced the launcher set and service arguments with session and experience.
+ (BOOL)isChatPeekFeatureEligibleWithSession:(id)session experience:(id)experience {
    if (SPKUnlockMessagePreviewEnabled()) {
        return YES;
    }
    return %orig;
}

+ (BOOL)isUpsellEligibleWithLauncherSet:(id)set consumerSubsService:(id)service {
    if (SPKUnlockMessagePreviewEnabled()) {
        return NO;
    }
    return %orig;
}

// IG 442 replaced the launcher set and service arguments with a single session argument. Older
// builds do not define this selector, so the hook binds nothing there.
+ (BOOL)isUpsellEligibleWithSession:(id)session {
    if (SPKUnlockMessagePreviewEnabled()) {
        return NO;
    }
    return %orig;
}

+ (BOOL)isThreadEligibleForPreview:(id)preview {
    if (SPKUnlockMessagePreviewEnabled()) {
        return YES;
    }
    return %orig;
}

%end

// Demangled: IGConsumerSubsDirectChatPeeks.IGConsumerSubsDirectChatPeekNuxHelper
%hook _TtC29IGConsumerSubsDirectChatPeeks37IGConsumerSubsDirectChatPeekNuxHelper

+ (BOOL)shouldShowNuxOnTapWithLauncherSet:(id)set userSession:(id)session {
    if (SPKUnlockMessagePreviewEnabled()) {
        return NO;
    }
    return %orig;
}

%end

// IG 458 split the inbox feature manager up. The context menu coordinator asks the
// chat peek controller for the preview through a protocol message, while the
// eligibility checks behind it are Swift-only calls no hook can reach. Building the
// receipt-free preview here is what unlocks it on 458.
%hook IGDirectInboxChatPeekController
- (id)previewViewControllerForThreadId:(id)threadId experience:(id)experience {
    id session = [SPKUtils getIvarForObj:self name:"userSession"];
    if (!session)
        return %orig;
    return SPKMessagePreviewController(threadId, session) ?: %orig;
}

- (BOOL)chatPeekPreviewHandler:(id)handler isThreadStillEligibleForPreview:(id)threadId {
    if (SPKUnlockMessagePreviewEnabled())
        return YES;
    return %orig;
}
%end

// Objective-C class managing direct inbox features (gone in 458)
%hook IGDirectInboxFeatureManager

- (BOOL)_isChatPeekEligibleForThreadId:(id)threadId {
    if (SPKUnlockMessagePreviewEnabled()) {
        return YES;
    }
    return %orig;
}

// IG 453 added a trailing experience argument.
- (BOOL)_isChatPeekEligibleForThreadId:(id)threadId experience:(id)experience {
    if (SPKUnlockMessagePreviewEnabled()) {
        return YES;
    }
    return %orig;
}

%end

%end

// The inbox builds a thread's context menu only when tab swiping is on or config
// 70689 param 0 is true. With both off it returns no configuration: the old action
// sheet appears, there is nothing to attach a preview to, and lifting the finger
// counts as a tap that opens the chat. Read on every long press, so the preference
// applies live.
static void SPKMessagePreviewForceInboxContextMenu(void) {
    SPKMobileConfigParamSpec spec = {0, SPKMobileConfigParamTypeBool};
    unsigned long long param = 0;
    if (SPKMobileConfigResolveParams(70689, &spec, 1, &param))
        SPKMobileConfigOverrideBool(param, @"msgs_unlock_preview", YES);
}

void SPKInstallUnlockMessagePreviewHooksIfEnabled(void) {
    // Check if the eligibility class exists in the current Instagram runtime
    if (NSClassFromString(@"_TtC29IGConsumerSubsDirectChatPeeks39IGConsumerSubsDirectChatPeekEligibility") == nil) {
        return;
    }

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKUnlockMessagePreviewHooks,
              IGDirectInboxChatPeekController = SPKResolveIGClass(@"IGDirectInboxContextMenu.IGDirectInboxChatPeekController", nil));
        SPKDirectInboxMenuRegisterTransformer(@"message_preview", 0, ^UIMenu *(SPKDirectThreadContext *context, id viewModel, UIMenu *menu) {
            (void)context;
            (void)viewModel;
            return SPKUnlockMessagePreviewEnabled() ? SPKMessagePreviewMenuByRemovingUpsell(menu) : menu;
        });
        // Instagram checks the subscription and the upsell before it asks for a preview
        // controller, in Swift calls no hook reaches. An account offered neither gets
        // nil without the hooks above ever running.
        SPKDirectInboxMenuSetPreviewFallback(^UIViewController *(SPKDirectThreadContext *context) {
            return SPKMessagePreviewController(context.threadId, [SPKUtils activeUserSession]);
        });
        SPKMessagePreviewForceInboxContextMenu();
        SPKDirectInboxMenuInstallHooksIfNeeded();
    });
}
