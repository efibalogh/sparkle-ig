#import "ChatPreviewOpenAtMessage.h"

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "../../Shared/Messages/SPKDirectSeenContext.h"
#import "../../Utils.h"

// Opens a chat at the message its preview was scrolled to.
//
// Instagram can open a chat at a message, as it does from a message search result:
// the request a chat screen is built from carries an action naming the message, and
// the message list then fetches older pages until it has it and starts there. The
// inbox leaves that action empty, so it is filled in here for the one chat opened
// from a scrolled preview.
//
// That alone starts the chat at its newest message and then animates up to the wanted
// one, and scrolls to the bottom that Instagram queues while the list loads can undo
// it. The pages the preview fetched are already in the new chat's list, so the list is
// put in place here on its first load and kept there while the chat settles.

static NSString *SPKOpenAtThreadId;
static NSString *SPKOpenAtMessageId;
static CFTimeInterval SPKOpenAtDeadline;

/// How long the list is kept in place once the message is in it: the opening
/// transition and the updates that arrive during it.
static const CFTimeInterval kSPKOpenAtHoldDuration = 1.5;

/// The message an opening chat is being placed at. The deadline first allows for the
/// pages Instagram may have to fetch, then for the hold above.
static NSString *SPKOpenAtPlacingMessageId;
static CFTimeInterval SPKOpenAtPlacingDeadline;
static BOOL SPKOpenAtPlaced;

static id (*SPKOrigCreateThreadViewController)(id, SEL, id);
static void (*SPKOrigAutoscrollToThreadItem)(id, SEL, id, BOOL, long long);
static void (*SPKOrigDidPerformListUpdates)(id, SEL, unsigned long long, BOOL);
static void (*SPKOrigDidCompleteFirstListUpdate)(id, SEL);
static void (*SPKOrigScrollToBottom)(id, SEL, BOOL, id);

/// Fills an empty object ivar. The classes involved have no setters or reachable
/// initializers. They release their ivars on dealloc, so the value is stored retained.
static BOOL SPKOpenAtFillIvar(id object, const char *name, id value) {
    Ivar ivar = object ? class_getInstanceVariable(object_getClass(object), name) : NULL;
    if (!ivar || !value)
        return NO;
    void **slot = (void **)((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar));
    if (*slot)
        return NO;
    *slot = (void *)CFBridgingRetain(value);
    return YES;
}

/// "Scroll to this message". Both classes are tagged unions whose zero subtype, the
/// value a new instance has, is the case wanted here.
static id SPKOpenAtAction(NSString *messageId) {
    Class itemClass = NSClassFromString(@"IGDirectThreadItem");
    Class actionClass = NSClassFromString(@"IGDirectThreadItemAction");
    if (!itemClass || !actionClass)
        return nil;
    id item = class_createInstance(itemClass, 0);
    id action = class_createInstance(actionClass, 0);
    if (!SPKOpenAtFillIvar(item, "_message_messageId", [messageId copy]) ||
        !SPKOpenAtFillIvar(action, "_scrollToMessage_threadItem", item))
        return nil;
    return action;
}

static id SPKCreateThreadViewController(id self, SEL _cmd, id request) {
    NSString *threadId = SPKOpenAtThreadId;
    NSString *messageId = SPKOpenAtMessageId;
    if (messageId) {
        SPKOpenAtThreadId = nil;
        SPKOpenAtMessageId = nil;
        id requestThreadId = nil;
        @try {
            requestThreadId = [request valueForKeyPath:@"thread.threadId"];
        } @catch (__unused NSException *exception) {
        }
        if (![requestThreadId isKindOfClass:[NSString class]])
            requestThreadId = SPKDirectThreadContextFromSource([SPKUtils getIvarForObj:request name:"thread"]).threadId;
        BOOL sameThread = [threadId isEqualToString:requestThreadId];
        BOOL inTime = CACurrentMediaTime() < SPKOpenAtDeadline;
        BOOL applied = sameThread && inTime && SPKOpenAtFillIvar(request, "threadItemAction", SPKOpenAtAction(messageId));
        if (applied) {
            SPKOpenAtPlacingMessageId = messageId;
            SPKOpenAtPlaced = NO;
            // Instagram may fetch several pages before it reaches the message.
            SPKOpenAtPlacingDeadline = CACurrentMediaTime() + 15.0;
        }
        SPKLog(@"Messages", @"[Sparkle MessagePreview] Opening chat at the scrolled message applied=%d sameThread=%d inTime=%d",
               applied, sameThread, inTime);
    }
    return SPKOrigCreateThreadViewController(self, _cmd, request);
}

/// Whether `orchestrator` runs the message list of the chat being placed. The preview
/// is still on its way out and has a list of its own.
static BOOL SPKOpenAtIsPlacing(id orchestrator) {
    if (!SPKOpenAtPlacingMessageId)
        return NO;
    if (CACurrentMediaTime() > SPKOpenAtPlacingDeadline) {
        SPKOpenAtPlacingMessageId = nil;
        return NO;
    }
    UIViewController *controller = [SPKUtils getIvarForObj:orchestrator name:"_viewController"];
    if (![controller isKindOfClass:[UIViewController class]])
        return NO;
    Class previewClass = SPKCachedClass("_TtC39IGDirectLightweightThreadViewController39IGDirectLightweightThreadViewController");
    for (UIViewController *parent = controller; parent; parent = parent.parentViewController) {
        if (previewClass && [parent isKindOfClass:previewClass])
            return NO;
    }
    return YES;
}

/// Puts the message in the middle of the list, once the list has it.
static void SPKOpenAtPlace(id orchestrator) {
    static BOOL placing;
    if (placing || !SPKOpenAtIsPlacing(orchestrator))
        return;
    UIScrollView *list = [SPKUtils getIvarForObj:orchestrator name:"_collectionView"];
    if ([list isKindOfClass:[UIScrollView class]] && (list.isTracking || list.isDragging || list.isDecelerating)) {
        SPKOpenAtPlacingMessageId = nil;
        return;
    }
    SEL lookupSelector = NSSelectorFromString(@"_messageViewModelToScrollToForServerIdentifier:");
    SEL scrollSelector = NSSelectorFromString(@"autoscrollToMessage:animated:");
    if (![orchestrator respondsToSelector:lookupSelector] || ![orchestrator respondsToSelector:scrollSelector])
        return;
    NSString *messageId = SPKOpenAtPlacingMessageId;
    if (!((id (*)(id, SEL, id))objc_msgSend)(orchestrator, lookupSelector, messageId))
        return;
    if (!SPKOpenAtPlaced) {
        SPKOpenAtPlaced = YES;
        SPKOpenAtPlacingDeadline = CACurrentMediaTime() + kSPKOpenAtHoldDuration;
    }
    placing = YES;
    [UIView performWithoutAnimation:^{
        ((void (*)(id, SEL, id, BOOL))objc_msgSend)(orchestrator, scrollSelector, messageId, NO);
    }];
    placing = NO;
}

static void SPKDidPerformListUpdates(id self, SEL _cmd, unsigned long long reason, BOOL wasAtBottom) {
    SPKOrigDidPerformListUpdates(self, _cmd, reason, wasAtBottom);
    SPKOpenAtPlace(self);
}

static void SPKDidCompleteFirstListUpdate(id self, SEL _cmd) {
    SPKOrigDidCompleteFirstListUpdate(self, _cmd);
    SPKOpenAtPlace(self);
}

// The original still runs, since Instagram does more in its completion than scroll.
static void SPKScrollToBottom(id self, SEL _cmd, BOOL animated, id completion) {
    BOOL placing = SPKOpenAtIsPlacing(self);
    SPKOrigScrollToBottom(self, _cmd, placing ? NO : animated, completion);
    if (placing)
        SPKOpenAtPlace(self);
}

// Instagram's own scroll to the message. It still fetches the pages leading to a
// message the list does not have, but must not animate.
static void SPKAutoscrollToThreadItem(id self, SEL _cmd, id item, BOOL animated, long long source) {
    if (SPKOpenAtIsPlacing(self) &&
        [SPKOpenAtPlacingMessageId isEqual:[SPKUtils getIvarForObj:item name:"_message_messageId"]])
        animated = NO;
    SPKOrigAutoscrollToThreadItem(self, _cmd, item, animated, source);
}

static void SPKOpenAtHook(Class cls, NSString *selectorName, IMP replacement, IMP *original) {
    SEL selector = NSSelectorFromString(selectorName);
    if (cls && class_getInstanceMethod(cls, selector))
        MSHookMessageEx(cls, selector, replacement, original);
    else
        SPKLog(@"Messages", @"[Sparkle MessagePreview] Cannot place chats: %@ is missing", selectorName);
}

void SPKChatPreviewOpenThreadAtMessage(NSString *threadId, NSString *messageId) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKOpenAtHook(SPKResolveIGClass(@"IGDirectThreadViewControllerFactory.IGDirectThreadViewControllerFactory", nil),
                      @"createThreadViewControllerWith:",
                      (IMP)SPKCreateThreadViewController, (IMP *)&SPKOrigCreateThreadViewController);
        Class orchestratorClass = NSClassFromString(@"IGDirectMessageListUpdateOrchestrator");
        SPKOpenAtHook(orchestratorClass, @"_didPerformListKitUpdatesWithUpdateReason:wasAtBottom:",
                      (IMP)SPKDidPerformListUpdates, (IMP *)&SPKOrigDidPerformListUpdates);
        SPKOpenAtHook(orchestratorClass, @"_didCompleteFirstListKitUpdate",
                      (IMP)SPKDidCompleteFirstListUpdate, (IMP *)&SPKOrigDidCompleteFirstListUpdate);
        SPKOpenAtHook(orchestratorClass, @"scrollToBottomAnimated:completion:",
                      (IMP)SPKScrollToBottom, (IMP *)&SPKOrigScrollToBottom);
        SPKOpenAtHook(orchestratorClass, @"autoscrollToThreadItemIfPossibleWithIdentifier:isAnimated:source:",
                      (IMP)SPKAutoscrollToThreadItem, (IMP *)&SPKOrigAutoscrollToThreadItem);
    });
    SPKOpenAtThreadId = messageId ? [threadId copy] : nil;
    SPKOpenAtMessageId = [messageId copy];
    SPKOpenAtPlacingMessageId = nil;
    // Opening waits for the menu to close and may fetch the chat first. Past this the
    // request belongs to a tap that went nowhere.
    SPKOpenAtDeadline = CACurrentMediaTime() + 5.0;
}
