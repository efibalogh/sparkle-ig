#import <objc/runtime.h>
#import <dlfcn.h>

#import "Header.h"

// Instagram keeps the list of signed-in users (`IGSessionData`) in its group
// defaults through `NSUserDefaults (IGAuthStoreType)`. On a sideloaded install
// `+[METAAppGroup appGroupForGroupName:]` resolves to nil, so messages to that
// defaults instance are no-ops: the list is never written and never read.
// After a force-quit Instagram then sees no saved user, clears the auth
// headers and shows the account picker again.
//
// Mirror the session through `standardUserDefaults`, which always exists: the
// persist path backs the list up there, and the startup path restores it when
// Instagram is about to start with an empty list. See sparkle-ig#50.

@interface NSObject (SPKSideloadIGSessionData)
- (NSArray *)users;
@end

@interface NSUserDefaults (SPKSideloadIGAuthStore)
- (void)writeSessionData:(id)data extras:(id)extras;
- (id)readSessionDataForAppType:(long long)appType;
@end

static NSUInteger SPKUserCount(id sessionData) {
	if (![sessionData respondsToSelector:@selector(users)]) return 0;
	id users = [sessionData users];
	return [users isKindOfClass:[NSArray class]] ? [users count] : 0;
}

static void (*SPKOriginalPersistAuthenticatedUsers)(id, SEL);

static void SPKPersistAuthenticatedUsers(id self, SEL _cmd) {
	SPKOriginalPersistAuthenticatedUsers(self, _cmd);

	Ivar ivar = class_getInstanceVariable(object_getClass(self), "_sessionData");
	id sessionData = ivar ? object_getIvar(self, ivar) : nil;
	// Never store an empty list: the startup clearAll would overwrite the backup.
	if (SPKUserCount(sessionData) == 0) return;

	NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
	if (![defaults respondsToSelector:@selector(writeSessionData:extras:)]) return;
	[defaults writeSessionData:sessionData extras:nil];
}

static id (*SPKOriginalInitWithSessionData)(id, SEL, id);

static id SPKInitWithSessionData(id self, SEL _cmd, id sessionData) {
	if (SPKUserCount(sessionData) == 0) {
		NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
		if ([defaults respondsToSelector:@selector(readSessionDataForAppType:)]) {
			long long (*appType)(void) = (long long (*)(void))dlsym(
				RTLD_DEFAULT, "IGCurrentAppType_DO_NOT_USE_REPLACE_WITH_X_PLUGINS");
			id restored = [defaults readSessionDataForAppType:appType ? appType() : 0];
			if (SPKUserCount(restored) > 0) sessionData = restored;
		}
	}
	return SPKOriginalInitWithSessionData(self, _cmd, sessionData);
}

%ctor {
	if (isAppExtensionProcess()) return;

	Class authServiceClass = NSClassFromString(@"IGAuthService");
	if (!authServiceClass) return;

	Method persistMethod = class_getInstanceMethod(authServiceClass,
		NSSelectorFromString(@"persistAuthenticatedUsers"));
	if (persistMethod) {
		SPKOriginalPersistAuthenticatedUsers = (void (*)(id, SEL))method_setImplementation(
			persistMethod, (IMP)SPKPersistAuthenticatedUsers);
		SPKSideloadLog(@"Hooked IGAuthService persistAuthenticatedUsers for session persistence");
	}

	Method initMethod = class_getInstanceMethod(authServiceClass,
		NSSelectorFromString(@"initWithSessionData:"));
	if (initMethod) {
		SPKOriginalInitWithSessionData = (id (*)(id, SEL, id))method_setImplementation(
			initMethod, (IMP)SPKInitWithSessionData);
		SPKSideloadLog(@"Hooked IGAuthService initWithSessionData: for session persistence");
	}
}
