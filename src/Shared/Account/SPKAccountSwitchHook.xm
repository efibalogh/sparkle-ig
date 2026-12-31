#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../ActionButton/ActionButtonCore.h"
#import "SPKAccountManager.h"
#import "SPKAccountSwitchHook.h"

// What Instagram logs a switch made by a tapped push as.
static const long long kSPKAccountSwitchEntryPointPush = 17;

// Keeps SPKAccountManager's cached account in sync with in-app account switches,
// which don't background the app (so the foreground refresh never fires). We set
// the new account BEFORE %orig so the feed/UI that rebuilds during the switch
// already reads the correct per-account namespace, and refresh the action-button
// chrome so its icons reflect the new account immediately.
static void SPKAccountSwitchNotePK(NSString *pk) {
    if (pk.length == 0)
        return;
    [[SPKAccountManager shared] noteSwitchedToAccountPK:pk];
    [[NSNotificationCenter defaultCenter] postNotificationName:SPKActionButtonConfigurationDidChangeNotification object:nil];
}

%hook IGAccountSwitcher

- (long long)switchToUserWithPK:(id)pk
          destinationAppSurface:(id)surface
                 destinationURL:(id)url
                     entryPoint:(long long)point
                    loggingData:(id)data {
    NSString *pkString = [pk isKindOfClass:[NSString class]] ? pk : ([pk respondsToSelector:@selector(stringValue)] ? [pk stringValue] : [pk description]);
    SPKAccountSwitchNotePK(pkString);
    return %orig;
}

- (long long)switchToUser:(id)user
    destinationAppSurface:(id)surface
           destinationURL:(id)url
               entryPoint:(long long)point
              loggingData:(id)data {
    SPKAccountSwitchNotePK([SPKUtils pkFromIGUser:user]);
    return %orig;
}

%end

// Instagram creates its one switcher before any hook of ours is in place and has no
// accessor for it, so it is read from the login objects that hold on to it.
static IGAccountSwitcher *SPKAccountSwitcherInstance(void) {
    Class coordinatorClass = %c(IGAppCoordinator);
    id object = [coordinatorClass respondsToSelector:@selector(sharedInstance)] ? [coordinatorClass sharedInstance] : nil;
    for (NSString *name in @[ @"_sessionManager", @"_authenticator", @"_accountSwitching" ]) {
        id next = [SPKUtils getIvarForObj:object name:name.UTF8String];
        if (!next) {
            SPKLog(@"General", @"[Sparkle] Account switcher not found: no %@ on %@", name, object ? NSStringFromClass([object class]) : @"nil");
            return nil;
        }
        object = next;
    }
    return object;
}

BOOL SPKAccountSwitchToPK(NSString *pk) {
    IGAccountSwitcher *switcher = SPKAccountSwitcherInstance();
    Class surfaceClass = %c(IGMainAppSurfaceIntent);
    SEL switchSelector = @selector(switchToUserWithPK:destinationAppSurface:destinationURL:entryPoint:loggingData:);
    if (pk.length == 0 || ![switcher respondsToSelector:switchSelector] || ![surfaceClass respondsToSelector:@selector(timeline)]) {
        SPKLog(@"General", @"[Sparkle] Account switch unavailable switcher=%d", switcher != nil);
        return NO;
    }
    if ([switcher respondsToSelector:@selector(canSwitchAccounts)] && ![switcher canSwitchAccounts]) {
        SPKLog(@"General", @"[Sparkle] Account switch refused by Instagram");
        return NO;
    }
    long long result = [switcher switchToUserWithPK:pk
                              destinationAppSurface:[surfaceClass timeline]
                                     destinationURL:nil
                                         entryPoint:kSPKAccountSwitchEntryPointPush
                                        loggingData:nil];
    SPKLog(@"General", @"[Sparkle] Account switch requested result=%lld", result);
    return YES;
}

extern "C" void SPKInstallAccountSwitchHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init;
    });
}
