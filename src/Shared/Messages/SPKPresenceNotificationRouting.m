#import "SPKPresenceNotificationRouting.h"

#import <QuartzCore/QuartzCore.h>
#import <UserNotifications/UserNotifications.h>

#import "../../Utils.h"
#import "../Account/SPKAccountSwitchHook.h"
#import "../ActionButton/ActionButtonLookupUtils.h"
#import "SPKDirectSeenContext.h"
#import "SPKPresenceTracking.h"

static NSString *const kSPKPresenceThreadIDKey = @"SPKPresenceThreadID";
static NSString *const kSPKPresenceUserPKKey = @"SPKPresenceUserPK";
static NSString *const kSPKPresenceOwnerPKKey = @"SPKPresenceOwnerPK";

// A tap can launch Instagram from scratch, and a chat link opened before the account
// session and its window exist goes nowhere.
static const NSTimeInterval kSPKPresenceOpenRetryInterval = 0.25;
static const NSUInteger kSPKPresenceOpenMaxAttempts = 40;
// After an account switch the new session is in place before its screens are.
static const NSTimeInterval kSPKPresenceOpenSwitchSettle = 0.75;

// How long after the link is handed over Instagram may take to show the chat.
static const CFTimeInterval kSPKPresenceAnimateWindow = 3.0;

static __weak UIViewController *sSPKPresenceVisibleChat = nil;
static CFTimeInterval sSPKPresenceAnimateUntil = 0;

NSDictionary *SPKPresenceNotificationUserInfo(NSString *pk, NSString *threadID, NSString *ownerPK) {
    NSMutableDictionary *userInfo = [@{kSPKPresenceNotificationMarker : @YES} mutableCopy];
    if (threadID.length > 0)
        userInfo[kSPKPresenceThreadIDKey] = threadID;
    if (pk.length > 0)
        userInfo[kSPKPresenceUserPKKey] = pk;
    if (ownerPK.length == 0)
        ownerPK = [SPKUtils currentUserPK];
    if (ownerPK.length > 0)
        userInfo[kSPKPresenceOwnerPKKey] = ownerPK;
    return [userInfo copy];
}

static BOOL SPKPresenceIsActivityUserInfo(NSDictionary *userInfo) {
    return [userInfo isKindOfClass:NSDictionary.class] && [userInfo[kSPKPresenceNotificationMarker] boolValue];
}

#pragma mark - Opening

static BOOL SPKPresenceChatIsOnScreen(NSString *threadID) {
    UIViewController *chat = sSPKPresenceVisibleChat;
    if (!chat.viewIfLoaded.window || chat.view.window.rootViewController.presentedViewController)
        return NO;
    return [SPKDirectThreadContextFromSource(chat).threadId isEqualToString:threadID];
}

static void SPKPresenceOpenThreadNow(NSString *threadID) {
    if (SPKPresenceChatIsOnScreen(threadID)) {
        SPKLog(@"Presence", @"[Sparkle Presence] notification tap thread=%@ already on screen", threadID);
        return;
    }
    NSURLComponents *components = [NSURLComponents new];
    components.scheme = @"instagram";
    components.host = @"direct-thread";
    components.queryItems = @[ [NSURLQueryItem queryItemWithName:@"thread_id" value:threadID] ];
    sSPKPresenceAnimateUntil = CACurrentMediaTime() + kSPKPresenceAnimateWindow;
    BOOL opened = [SPKUtils openInstagramMediaURL:components.URL];
    if (!opened)
        sSPKPresenceAnimateUntil = 0;
    SPKLog(@"Presence", @"[Sparkle Presence] notification tap url=%@ opened=%d", components.URL, opened);
}

// Waits for the app and the account the chat belongs to, switching to that account
// first when another one is active.
static void SPKPresenceOpenThread(NSString *threadID, NSString *ownerPK, BOOL switched, NSUInteger attempt) {
    NSString *currentPK = [SPKUtils currentUserPK];
    BOOL ready = UIApplication.sharedApplication.applicationState == UIApplicationStateActive && currentPK.length > 0;
    if (attempt == 0 && !switched) {
        SPKLog(@"Presence", @"[Sparkle Presence] notification tap thread=%@ owner=%@ current=%@",
               threadID, ownerPK ?: @"unknown", currentPK ?: @"none");
    }
    BOOL rightAccount = ownerPK.length == 0 || [ownerPK isEqualToString:currentPK];

    if (ready && rightAccount) {
        if (!switched) {
            SPKPresenceOpenThreadNow(threadID);
            return;
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kSPKPresenceOpenSwitchSettle * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if ([ownerPK isEqualToString:[SPKUtils currentUserPK]])
                SPKPresenceOpenThreadNow(threadID);
        });
        return;
    }
    if (ready && !switched) {
        SPKLog(@"Presence", @"[Sparkle Presence] notification tap thread=%@ switching account", threadID);
        // A sheet left open would sit over the account being switched to.
        [SPKUtils dismissPresentedViewControllers];
        if (!SPKAccountSwitchToPK(ownerPK))
            return;
        switched = YES;
        attempt = 0;
    }
    if (attempt >= kSPKPresenceOpenMaxAttempts) {
        SPKLog(@"Presence", @"[Sparkle Presence] notification tap gave up thread=%@ session=%d switched=%d",
               threadID, currentPK.length > 0, switched);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kSPKPresenceOpenRetryInterval * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SPKPresenceOpenThread(threadID, ownerPK, switched, attempt + 1);
    });
}

BOOL SPKPresenceHandleNotificationTap(NSDictionary *userInfo) {
    if (!SPKPresenceIsActivityUserInfo(userInfo))
        return NO;
    NSString *threadID = SPKStringFromValue(userInfo[kSPKPresenceThreadIDKey]);
    if (threadID.length == 0) {
        SPKLog(@"Presence", @"[Sparkle Presence] notification tap has no thread");
        return YES;
    }
    NSString *ownerPK = SPKStringFromValue(userInfo[kSPKPresenceOwnerPKKey]);
    dispatch_async(dispatch_get_main_queue(), ^{
        SPKPresenceOpenThread(threadID, ownerPK, NO, 0);
    });
    return YES;
}

#pragma mark - Animating

static BOOL SPKPresenceIsChatScreen(UIViewController *controller) {
    if ([NSStringFromClass(controller.class) containsString:@"DirectThread"])
        return YES;
    for (UIViewController *child in controller.childViewControllers) {
        if ([NSStringFromClass(child.class) containsString:@"DirectThread"])
            return YES;
    }
    return NO;
}

void SPKPresenceNavigate(UINavigationController *navigation, UIViewController *target, BOOL animated, void (^navigate)(BOOL animated)) {
    if (sSPKPresenceAnimateUntil == 0 || !target || CACurrentMediaTime() > sSPKPresenceAnimateUntil) {
        navigate(animated);
        return;
    }
    BOOL chat = SPKPresenceIsChatScreen(target);
    BOOL onScreen = navigation.viewIfLoaded.window != nil;
    BOOL animationsEnabled = UIView.areAnimationsEnabled;
    SPKLog(@"Presence", @"[Sparkle Presence] notification tap navigation target=%@ chat=%d animated=%d onScreen=%d animationsEnabled=%d",
           NSStringFromClass(target.class), chat, animated, onScreen, animationsEnabled);
    // A stack that is not on screen yet has nothing to slide over.
    if (!chat || !onScreen || navigation.topViewController == target) {
        navigate(animated);
        return;
    }
    // The window stays open: one entry point can call another with its own flag.
    if (!animationsEnabled)
        [UIView setAnimationsEnabled:YES];
    navigate(YES);
    if (!animationsEnabled)
        [UIView setAnimationsEnabled:NO];
}

#pragma mark - Clearing

// The other person in a 1:1, or nil for a group. Matches online and offline
// notifications, which are about a person and may carry no thread.
static NSString *SPKPresencePartnerPK(SPKDirectThreadContext *context, NSString *ownerPK) {
    if (context.isGroup)
        return nil;
    NSString *partner = nil;
    for (NSDictionary *user in context.users) {
        NSString *pk = [user isKindOfClass:NSDictionary.class] ? SPKStringFromValue(user[@"pk"]) : nil;
        if (pk.length == 0 || [pk isEqualToString:ownerPK])
            continue;
        if (partner)
            return nil;
        partner = pk;
    }
    return partner;
}

static void SPKPresenceClearDelivered(NSArray<UNNotification *> *notifications, UIViewController *chat) {
    SPKDirectThreadContext *context = SPKDirectThreadContextFromSource(chat);
    if (context.threadId.length == 0)
        return;
    NSString *currentPK = [SPKUtils currentUserPK];
    NSString *partnerPK = SPKPresencePartnerPK(context, currentPK);

    NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
    for (UNNotification *notification in notifications) {
        NSDictionary *userInfo = notification.request.content.userInfo;
        NSString *ownerPK = SPKStringFromValue(userInfo[kSPKPresenceOwnerPKKey]);
        if (ownerPK.length > 0 && currentPK.length > 0 && ![ownerPK isEqualToString:currentPK])
            continue;
        NSString *threadID = SPKStringFromValue(userInfo[kSPKPresenceThreadIDKey]);
        BOOL matches = threadID.length > 0
                           ? [threadID isEqualToString:context.threadId]
                           : (partnerPK.length > 0 && [SPKStringFromValue(userInfo[kSPKPresenceUserPKKey]) isEqualToString:partnerPK]);
        if (matches)
            [identifiers addObject:notification.request.identifier];
    }
    if (identifiers.count == 0)
        return;
    [UNUserNotificationCenter.currentNotificationCenter removeDeliveredNotificationsWithIdentifiers:identifiers];
    SPKLog(@"Presence", @"[Sparkle Presence] cleared %lu notifications thread=%@", (unsigned long)identifiers.count, context.threadId);
}

void SPKPresenceClearNotificationsForVisibleChat(void) {
    __weak UIViewController *weakChat = sSPKPresenceVisibleChat;
    if (!weakChat)
        return;
    [UNUserNotificationCenter.currentNotificationCenter getDeliveredNotificationsWithCompletionHandler:^(NSArray<UNNotification *> *notifications) {
        NSMutableArray<UNNotification *> *ours = [NSMutableArray array];
        for (UNNotification *notification in notifications) {
            if (SPKPresenceIsActivityUserInfo(notification.request.content.userInfo))
                [ours addObject:notification];
        }
        // Reading the chat is left until there is something to match it against.
        if (ours.count == 0)
            return;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *chat = weakChat;
            if (chat)
                SPKPresenceClearDelivered(ours, chat);
        });
    }];
}

void SPKPresenceNoteChatAppeared(UIViewController *controller) {
    sSPKPresenceVisibleChat = controller;
    sSPKPresenceAnimateUntil = 0;
    SPKPresenceClearNotificationsForVisibleChat();
}

void SPKPresenceNoteChatDisappeared(UIViewController *controller) {
    if (sSPKPresenceVisibleChat == controller)
        sSPKPresenceVisibleChat = nil;
}
