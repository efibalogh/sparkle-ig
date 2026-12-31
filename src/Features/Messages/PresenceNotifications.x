#import "../../InstagramHeaders.h"
#import "../../Shared/ActionButton/ActionButtonLookupUtils.h"
#import "../../Shared/Messages/SPKPresenceNotificationRouting.h"
#import "../../Shared/Messages/SPKPresenceTracking.h"
#import "../../Utils.h"

#import <UserNotifications/UserNotifications.h>
#import <dlfcn.h>
#import <objc/runtime.h>

// Sampling what Instagram already believed has to happen before the original
// implementation writes the new value, since that stored value is what the rest of
// the UI is drawn from. Only done for users we would actually notify about: this
// runs for everyone Instagram streams presence for.
static NSNumber *SPKPresenceSamplePriorState(NSString *userPk) {
    if (!SPKPresenceNotificationsEnabled() || !SPKPresenceAppliesToUser(userPk))
        return nil;
    return SPKPresenceIGActiveStateForPK(userPk);
}

// Installed unconditionally: SPKPresenceHandleUpdate re-reads the pref on every
// update, so the toggle takes effect without a restart. Presence is high-traffic,
// so the funnel bails on the disabled/untracked case before doing any work.
%hook IGPresenceManager

- (void)presenceRealtimeDataProvider:(id)provider
           didReceiveUpdateForUserPk:(id)pk
                            isActive:(BOOL)isActive
                    lastActivityAtMs:(double)lastActivityAtMs
                        capabilities:(unsigned long long)capabilities
                       correlationId:(id)correlationId
                       isCloseFriend:(BOOL)isCloseFriend {
    NSString *userPk = SPKStringFromValue(pk);
    NSNumber *prior = SPKPresenceSamplePriorState(userPk);
    %orig;
    SPKLog(@"Presence", @"[Sparkle Presence] raw update pk=%@ isActive=%d lastActivityAtMs=%f igPrior=%@",
           userPk, isActive, lastActivityAtMs, prior ?: @"unknown");
    SPKPresenceHandleUpdate(userPk, isActive, lastActivityAtMs, prior);
}

%end

// Newer builds carry a second realtime entry point alongside the delegate callback
// above, and presence arriving on it never reaches the other one. Watching only one
// of the two leaves our idea of a user's state stuck at whatever the other path last
// wrote, which is how a notification ends up disagreeing with the green dot.
//
// Grouped and installed by selector probe because it does not exist on older builds,
// where the delegate callback is still the only writer.
//
// The selector for it was renamed once already, so both spellings are carried and
// probed independently rather than assumed to be the same build's.
%group SPKPresenceUPC

%hook IGPresenceManager

- (void)handleUPCRealtimePresenceUpdateForUserPk:(id)pk
                                        isActive:(BOOL)isActive
                                lastActivityAtMs:(double)lastActivityAtMs
                                    capabilities:(unsigned long long)capabilities
                                   correlationId:(id)correlationId {
    NSString *userPk = SPKStringFromValue(pk);
    NSNumber *prior = SPKPresenceSamplePriorState(userPk);
    %orig;
    SPKLog(@"Presence", @"[Sparkle Presence] raw upc update pk=%@ isActive=%d lastActivityAtMs=%f igPrior=%@",
           userPk, isActive, lastActivityAtMs, prior ?: @"unknown");
    SPKPresenceHandleUpdate(userPk, isActive, lastActivityAtMs, prior);
}

%end

%end

%group SPKPresenceUnified

%hook IGPresenceManager

- (void)_unifiedPresenceDidReceiveRealtimeUpdateForUserPk:(id)pk
                                                 isActive:(BOOL)isActive
                                         lastActivityAtMs:(double)lastActivityAtMs
                                             capabilities:(unsigned long long)capabilities
                                            correlationId:(id)correlationId {
    NSString *userPk = SPKStringFromValue(pk);
    NSNumber *prior = SPKPresenceSamplePriorState(userPk);
    %orig;
    SPKLog(@"Presence", @"[Sparkle Presence] raw unified update pk=%@ isActive=%d lastActivityAtMs=%f igPrior=%@",
           userPk, isActive, lastActivityAtMs, prior ?: @"unknown");
    SPKPresenceHandleUpdate(userPk, isActive, lastActivityAtMs, prior);
}

%end

%end

// The dictionary is threadId -> typing state, but the value shape is not something
// to rely on: it has been a single status, a collection of them, and a nested
// dictionary keyed by pk. Collecting every IGDirectTypingStatus found underneath is
// version-proof. Keep the thread id with the sender: tracking is user-based, but
// notification copy must still distinguish a group burst from a 1:1 burst.
static void SPKPresenceCollectTypingStatuses(id node,
                                             NSMutableDictionary<NSString *, NSDictionary *> *out,
                                             NSUInteger depth,
                                             NSString *inheritedThreadID) {
    if (node == nil || depth > 3)
        return;

    Class statusClass = %c(IGDirectTypingStatus);
    if (statusClass && [node isKindOfClass:statusClass]) {
        IGDirectTypingStatus *status = node;
        if (!status.isActive)
            return;
        NSString *pk = SPKStringFromValue(status.userPk);
        if (pk.length == 0)
            return;
        NSString *threadID = SPKStringFromValue(status.threadId);
        if (threadID.length == 0)
            threadID = inheritedThreadID;
        NSDate *sentDate = [status.sentDate isKindOfClass:NSDate.class] ? status.sentDate : nil;
        NSString *eventKey = threadID.length > 0 ? [NSString stringWithFormat:@"%@:%@", threadID, pk] : pk;
        NSDictionary *existing = out[eventKey];
        NSDate *existingDate = [existing[@"sentDate"] isKindOfClass:NSDate.class] ? existing[@"sentDate"] : nil;
        if (!existing || (sentDate && (!existingDate || [sentDate compare:existingDate] == NSOrderedDescending))) {
            NSMutableDictionary *event = [@{ @"pk" : pk,
                                             @"sentDate" : sentDate ?: existingDate ?: NSDate.date } mutableCopy];
            if (threadID.length > 0)
                event[@"threadId"] = threadID;
            out[eventKey] = event;
        }
        return;
    }

    if ([node isKindOfClass:NSDictionary.class]) {
        [(NSDictionary *)node enumerateKeysAndObjectsUsingBlock:^(id key, id value, __unused BOOL *stop) {
            NSString *nextThreadID = inheritedThreadID;
            if (depth == 0) {
                NSString *candidate = SPKStringFromValue(key);
                if (candidate.length > 0)
                    nextThreadID = candidate;
            }
            SPKPresenceCollectTypingStatuses(value, out, depth + 1, nextThreadID);
        }];
        return;
    }
    if ([node isKindOfClass:NSArray.class] || [node isKindOfClass:NSSet.class]) {
        for (id value in (id<NSFastEnumeration>)node)
            SPKPresenceCollectTypingStatuses(value, out, depth + 1, inheritedThreadID);
    }
}

// Reads a stored Swift String property. The field has to be exactly the size of a
// String, so a build that retypes it is refused rather than misread.
static NSString *SPKPresenceSwiftStringIvar(id object, const char *name) {
    typedef CFTypeRef (*BridgeFunction)(uintptr_t, uintptr_t);
    static BridgeFunction bridge = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // String._bridgeToObjectiveC(), which returns a retained NSString.
        bridge = (BridgeFunction)dlsym(RTLD_DEFAULT, "$sSS10FoundationE19_bridgeToObjectiveCSo8NSStringCyF");
    });
    Class cls = object_getClass(object);
    Ivar ivar = class_getInstanceVariable(cls, name);
    if (!bridge || !ivar)
        return nil;

    ptrdiff_t offset = ivar_getOffset(ivar);
    ptrdiff_t next = (ptrdiff_t)class_getInstanceSize(cls);
    unsigned int count = 0;
    Ivar *ivars = class_copyIvarList(cls, &count);
    for (unsigned int i = 0; i < count; i++) {
        ptrdiff_t other = ivar_getOffset(ivars[i]);
        if (other > offset && other < next)
            next = other;
    }
    free(ivars);
    uintptr_t words[2] = {0, 0};
    if (offset <= 0 || next - offset != (ptrdiff_t)sizeof(words))
        return nil;
    memcpy(words, (uint8_t *)(__bridge void *)object + offset, sizeof(words));
    if (words[1] == 0)
        return nil;
    id value = CFBridgingRelease(bridge(words[0], words[1]));
    return [value isKindOfClass:NSString.class] ? value : nil;
}

// The signed-in account a typing service works for. It never changes for a service.
static NSString *SPKPresenceTypingServiceAccount(id service) {
    static const void *kAccountKey = &kAccountKey;
    NSString *cached = objc_getAssociatedObject(service, kAccountKey);
    if (cached)
        return cached;

    // An object ivar while the service was ObjC, a Swift String since.
    NSString *pk = class_getInstanceVariable(object_getClass(service), "_userPK")
                       ? SPKStringFromValue([SPKUtils getIvarForObj:service name:"_userPK"])
                       : SPKPresenceSwiftStringIvar(service, "userPK");
    if ([pk rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound)
        pk = nil;
    SPKLog(@"Presence", @"[Sparkle Presence] typing service=%p account=%@", service, pk ?: @"unreadable");
    if (pk.length == 0)
        return nil;
    objc_setAssociatedObject(service, kAccountKey, pk, OBJC_ASSOCIATION_COPY);
    return pk;
}

static void SPKPresenceHandleTypingStore(id service,
                                         id store,
                                         NSString *updatedThreadID,
                                         id updatedStatuses,
                                         NSString *source) {
    if (!SPKPresenceNotificationsEnabled())
        return;
    // The store is republished on every thread load during inbox sync. Skip the
    // walk when typing notifications are off or nobody is tracked.
    if (![SPKUtils getBoolPref:@"msgs_presence_notify_typing"] || !SPKPresenceHasAnyTarget())
        return;

    NSMutableDictionary<NSString *, NSDictionary *> *active = [NSMutableDictionary dictionary];
    SPKPresenceCollectTypingStatuses(store, active, 0, nil);
    // Some builds notify listeners with the per-thread value before publishing the
    // same value through the copied dictionary. Preserve the explicit thread id so
    // group activity is not lost in that window.
    SPKPresenceCollectTypingStatuses(updatedStatuses, active, 0, updatedThreadID);

    NSUInteger threadCount = [store isKindOfClass:NSDictionary.class] ? [(NSDictionary *)store count] : 0;
    if (active.count > 0) {
        SPKLog(@"Presence", @"[Sparkle Presence] typing snapshot source=%@ threads=%lu typing=%lu updatedThread=%@ updatedClass=%@",
               source ?: @"unknown",
               (unsigned long)threadCount,
               (unsigned long)active.count,
               updatedThreadID ?: @"none",
               updatedStatuses ? NSStringFromClass([updatedStatuses class]) : @"nil");
    }
    SPKPresenceHandleTypingSnapshot(active, SPKPresenceTypingServiceAccount(service));
}

// Typing state is replaced wholesale on every change, so the setter is the single
// point every incoming typing update passes through, on both the realtime and the
// delta path. Hooking it avoids having to reach the session-scoped service instance
// that addListener: would need.
%hook IGDirectTypingStatusService

- (void)setThreadIdToTypingStatuses:(NSDictionary *)statuses {
    %orig;
    SPKPresenceHandleTypingStore(self, statuses, nil, nil, @"store");
}

- (id)updatedTypingStatusesForThreadId:(id)threadIDValue {
    id statuses = %orig;
    if (SPKPresenceNotificationsEnabled()) {
        NSString *threadID = SPKStringFromValue(threadIDValue);
        NSDictionary *store = self.threadIdToTypingStatuses;
        SPKPresenceHandleTypingStore(self, store, threadID, statuses, @"thread");
    }
    return statuses;
}

%end

// IG 459 rewrote the service in Swift and dropped the store's setter, so the hook
// above no longer installs there. Every incoming typing update still enters through
// these @objc entry points, which the realtime and delta dispatchers call through
// the runtime. The store is read on the next main-queue turn so an update the
// service applies asynchronously is already in it. The snapshot handler diffs
// against the previous snapshot, so reading the same store twice is harmless.
static void SPKPresenceScheduleTypingStoreRead(IGDirectTypingStatusService *service, NSString *source) {
    if (!SPKPresenceNotificationsEnabled())
        return;
    __weak IGDirectTypingStatusService *weakService = service;
    dispatch_async(dispatch_get_main_queue(), ^{
        IGDirectTypingStatusService *strongService = weakService;
        if (!strongService || ![strongService respondsToSelector:@selector(threadIdToTypingStatuses)])
            return;
        SPKPresenceHandleTypingStore(strongService, strongService.threadIdToTypingStatuses, nil, nil, source);
    });
}

%group SPKPresenceTypingInbound

%hook IGDirectTypingStatusService

- (void)handleRealtimeOperationPayload:(id)payload envelopeData:(id)envelopeData loggingContext:(id)loggingContext {
    %orig;
    SPKPresenceScheduleTypingStoreRead(self, @"realtime");
}

- (void)irisDeltaHandlerDidApplyDelta:(id)delta {
    %orig;
    SPKPresenceScheduleTypingStoreRead(self, @"delta");
}

- (void)receiveMaisaOptimisticTypingStatus:(id)status {
    %orig;
    SPKPresenceScheduleTypingStoreRead(self, @"maisa");
}

- (BOOL)receiveMaisaOptimisticTypingStatus:(id)status waitBinding:(id)binding {
    BOOL result = %orig;
    SPKPresenceScheduleTypingStoreRead(self, @"maisa");
    return result;
}

%end

%end

// Activity notifications are only posted while Instagram is in the background, so one
// reaching this delegate means the app came back to the front in the moment between
// the state check and delivery. Answering with no presentation options drops it: the
// user is looking at the app, and handing it to Instagram's own handler would mean
// letting it parse a notification it never created.
%hook IGAppCoordinator

- (void)userNotificationCenter:(id)center willPresentNotification:(UNNotification *)notification withCompletionHandler:(void (^)(UNNotificationPresentationOptions))handler {
    NSDictionary *userInfo = notification.request.content.userInfo;
    if ([userInfo isKindOfClass:NSDictionary.class] && [userInfo[kSPKPresenceNotificationMarker] boolValue]) {
        if (handler)
            handler(UNNotificationPresentationOptionNone);
        return;
    }
    %orig;
}

%end

// Instagram clears a chat's own notifications when it is read, but it recognizes them
// by its push payload, so ours have to be cleared here.
%hook IGDirectThreadViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    SPKPresenceNoteChatAppeared((UIViewController *)self);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    SPKPresenceNoteChatDisappeared((UIViewController *)self);
}

%end

%hook IGNavigationController

- (void)pushViewController:(UIViewController *)controller animated:(BOOL)animated {
    SPKPresenceNavigate((UINavigationController *)self, controller, animated, ^(BOOL animate) {
        %orig(controller, animate);
    });
}

- (void)pushViewController:(UIViewController *)controller animated:(BOOL)animated navExtras:(id)extras transitionFocusItem:(id)item customAnimationProvider:(id)provider {
    SPKPresenceNavigate((UINavigationController *)self, controller, animated, ^(BOOL animate) {
        %orig(controller, animate, extras, item, provider);
    });
}

- (void)setViewControllers:(NSArray<UIViewController *> *)controllers animated:(BOOL)animated {
    SPKPresenceNavigate((UINavigationController *)self, controllers.lastObject, animated, ^(BOOL animate) {
        %orig(controllers, animate);
    });
}

%end

void SPKInstallPresenceNotificationsHooksIfEnabled(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!%c(IGPresenceManager)) {
            SPKLog(@"Presence", @"[Sparkle Presence] IGPresenceManager unavailable, activity notifications inactive");
            return;
        }
        %init;
        SEL upcSelector = @selector(handleUPCRealtimePresenceUpdateForUserPk:isActive:lastActivityAtMs:capabilities:correlationId:);
        if ([%c(IGPresenceManager) instancesRespondToSelector:upcSelector]) {
            %init(SPKPresenceUPC);
            SPKLog(@"Presence", @"[Sparkle Presence] UPC realtime path present, hooked");
        }
        SEL unifiedSelector = @selector(_unifiedPresenceDidReceiveRealtimeUpdateForUserPk:isActive:lastActivityAtMs:capabilities:correlationId:);
        if ([%c(IGPresenceManager) instancesRespondToSelector:unifiedSelector]) {
            %init(SPKPresenceUnified);
            SPKLog(@"Presence", @"[Sparkle Presence] Unified realtime path present, hooked");
        }
        Class typingService = %c(IGDirectTypingStatusService);
        if (!typingService) {
            SPKLog(@"Presence", @"[Sparkle Presence] IGDirectTypingStatusService unavailable, typing notifications inactive");
        } else if (!class_getInstanceMethod(typingService, @selector(setThreadIdToTypingStatuses:))) {
            // Each entry point is hooked only where this build has it.
            %init(SPKPresenceTypingInbound);
            SPKLog(@"Presence", @"[Sparkle Presence] Typing store setter gone, hooked inbound entry points");
        }
        SPKPresenceNoteStreamStarted();
        // Foregrounding is followed by IG replaying presence it already knew, which
        // should seed rather than notify.
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                                                        object:nil
                                                         queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *note) {
                                                        SPKPresenceNoteStreamStarted();
                                                        SPKPresenceClearNotificationsForVisibleChat();
                                                    }];
        SPKLog(@"Presence", @"[Sparkle Presence] Installed presence hooks, currentUserPK=%@", [SPKUtils currentUserPK]);
    });
}
