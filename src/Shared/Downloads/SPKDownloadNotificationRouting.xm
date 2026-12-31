#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import <objc/runtime.h>

#import "../../Utils.h"
#import "../Messages/SPKPresenceNotificationRouting.h"
#import "SPKDownloadBackgroundKeeper.h"
#import "SPKDownloadService.h"
#import "../Updates/SPKUpdateDownloadPresenter.h"

// Tapping the "Downloads finished" notification has to open Sparkle's download
// history, tapping an activity notification has to open its chat, tapping an
// update download notification has to install or retry it, and the only callback that reports the tap is
// -userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:
// on Instagram's own notification delegate. That delegate is an Instagram class
// whose name changes between versions, so it is reached through the setter that
// installs it rather than by name: whatever object arrives, its class is
// swizzled once, and everything that is not ours is passed straight through.

extern "C" NSString *const kSPKDownloadFinishedNotificationMarker;

static BOOL SPKResponseIsDownloadFinished(UNNotificationResponse *response) {
    if (![response isKindOfClass:UNNotificationResponse.class])
        return NO;
    NSDictionary *userInfo = response.notification.request.content.userInfo;
    if (![userInfo isKindOfClass:NSDictionary.class])
        return NO;
    return [userInfo[kSPKDownloadFinishedNotificationMarker] boolValue];
}

static void SPKOpenDownloadsForNotification(void) {
    // The tap can arrive before Instagram has a window to present from, so this
    // waits for the app to become active instead of presenting into nothing.
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        [SPKDownloadService presentDownloadsHistorySheet];
        return;
    }
    __block id observer = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                                                                          object:nil
                                                                           queue:NSOperationQueue.mainQueue
                                                                      usingBlock:^(NSNotification *note) {
                                                                          (void)note;
                                                                          [NSNotificationCenter.defaultCenter removeObserver:observer];
                                                                          observer = nil;
                                                                          [SPKDownloadService presentDownloadsHistorySheet];
                                                                      }];
}

typedef void (*SPKDidReceiveResponseIMP)(id, SEL, UNUserNotificationCenter *, UNNotificationResponse *, void (^)(void));

// Returns YES when the tapped notification was one of Sparkle's and has been handled.
static BOOL SPKHandleNotificationResponse(UNNotificationResponse *response) {
    if (SPKResponseIsDownloadFinished(response)) {
        SPKOpenDownloadsForNotification();
        return YES;
    }
    if (![response isKindOfClass:UNNotificationResponse.class])
        return NO;
    if ([SPKUpdateDownloadPresenter handleNotificationTapWithUserInfo:response.notification.request.content.userInfo])
        return YES;
    return SPKPresenceHandleNotificationTap(response.notification.request.content.userInfo);
}

static void SPKInstallResponseHookOnDelegate(id delegate) {
    if (!delegate)
        return;
    static NSHashTable *hookedClasses = nil;
    static NSMutableSet<NSValue *> *installedIMPs = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        hookedClasses = [NSHashTable hashTableWithOptions:NSPointerFunctionsOpaqueMemory | NSPointerFunctionsOpaquePersonality];
        installedIMPs = [NSMutableSet set];
    });
    Class cls = object_getClass(delegate);
    if (!cls)
        return;
    @synchronized(hookedClasses) {
        if ([hookedClasses containsObject:cls])
            return;
        [hookedClasses addObject:cls];

        SEL selector = @selector(userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:);
        Method existing = class_getInstanceMethod(cls, selector);
        // Inherited from a class that is already hooked.
        if (existing && [installedIMPs containsObject:[NSValue valueWithPointer:(const void *)method_getImplementation(existing)]])
            return;

        // Each class keeps its own original, so hooking a second delegate class
        // cannot redirect the first one's calls.
        SPKDidReceiveResponseIMP original = existing ? (SPKDidReceiveResponseIMP)method_getImplementation(existing) : NULL;
        IMP replacement = imp_implementationWithBlock(^(id receiver, UNUserNotificationCenter *center, UNNotificationResponse *response, void (^completionHandler)(void)) {
            if (!SPKHandleNotificationResponse(response) && original) {
                original(receiver, selector, center, response, completionHandler);
                return;
            }
            // Either handled here, or Instagram's delegate never implemented the
            // callback; the contract still has to be satisfied.
            if (completionHandler)
                completionHandler();
        });
        [installedIMPs addObject:[NSValue valueWithPointer:(const void *)replacement]];
        if (existing)
            method_setImplementation(existing, replacement);
        else
            class_addMethod(cls, selector, replacement, "v@:@@@?");
    }
    SPKLog(@"Downloads", @"notification response routing installed on %@", NSStringFromClass(cls));
}

%hook UNUserNotificationCenter

- (void)setDelegate:(id<UNUserNotificationCenterDelegate>)delegate {
    %orig;
    SPKInstallResponseHookOnDelegate(delegate);
}

%end

extern "C" void SPKInstallDownloadNotificationRoutingHooks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        %init;
        // The delegate is usually installed during launch, before this runs.
        SPKInstallResponseHookOnDelegate(UNUserNotificationCenter.currentNotificationCenter.delegate);
    });
}
