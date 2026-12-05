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

static id SPKSessionUsers(id sessionData) {
	if (!sessionData) return nil;

	// `users` is an Objective-C direct method in current Instagram builds, so
	// it is absent from the runtime method list. Read the backing ivar instead.
	Ivar ivar = class_getInstanceVariable([sessionData class], "_users");
	if (ivar) return object_getIvar(sessionData, ivar);

	if ([sessionData respondsToSelector:@selector(users)]) return [sessionData users];
	return nil;
}

static NSUInteger SPKUserCount(id sessionData) {
	id users = SPKSessionUsers(sessionData);
	// `_users` is an NSMutableOrderedSet, not an NSArray.
	return [users respondsToSelector:@selector(count)] ? [users count] : 0;
}

static void SPKBackupSessionData(id sessionData) {
	if (SPKUserCount(sessionData) == 0) return;

	NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
	if (![defaults respondsToSelector:@selector(writeSessionData:extras:)]) return;
	[defaults writeSessionData:sessionData extras:nil];
	// Force the backup to disk before Instagram can be force-quit.
	[defaults synchronize];
}

static void (*SPKOriginalPersistAuthenticatedUsers)(id, SEL);

static void SPKPersistAuthenticatedUsers(id self, SEL _cmd) {
	SPKOriginalPersistAuthenticatedUsers(self, _cmd);

	Ivar ivar = class_getInstanceVariable(object_getClass(self), "_sessionData");
	id sessionData = ivar ? object_getIvar(self, ivar) : nil;
	SPKSideloadLog(@"persistAuthenticatedUsers sessionData=%p users=%lu",
		sessionData, (unsigned long)SPKUserCount(sessionData));
	// Never store an empty list: the startup clearAll would overwrite the backup.
	SPKBackupSessionData(sessionData);
}

static id (*SPKOriginalInitWithSessionData)(id, SEL, id);

static id SPKInitWithSessionData(id self, SEL _cmd, id sessionData) {
	NSUInteger count = SPKUserCount(sessionData);
	SPKSideloadLog(@"initWithSessionData incoming sessionData=%p users=%lu",
		sessionData, (unsigned long)count);

	if (count == 0) {
		NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
		if ([defaults respondsToSelector:@selector(readSessionDataForAppType:)]) {
			long long (*appType)(void) = (long long (*)(void))dlsym(
				RTLD_DEFAULT, "IGCurrentAppType_DO_NOT_USE_REPLACE_WITH_X_PLUGINS");
			id restored = [defaults readSessionDataForAppType:appType ? appType() : 0];
			SPKSideloadLog(@"initWithSessionData restored sessionData=%p users=%lu",
				restored, (unsigned long)SPKUserCount(restored));
			if (SPKUserCount(restored) > 0) sessionData = restored;
		}
	} else {
		// If Instagram was started with a real session, make sure the backup exists.
		SPKBackupSessionData(sessionData);
	}
	return SPKOriginalInitWithSessionData(self, _cmd, sessionData);
}

%ctor {
	if (isAppExtensionProcess()) return;

	Class authServiceClass = NSClassFromString(@"IGAuthService");
	if (!authServiceClass) {
		// FBSharedFramework is a dependency of the app and is normally loaded
		// before this constructor runs. Load it explicitly just in case the
		// initializer order ever changes.
		NSString *frameworks = [[NSBundle mainBundle] privateFrameworksPath];
		NSString *path = [frameworks stringByAppendingPathComponent:
			@"FBSharedFramework.framework/FBSharedFramework"];
		if (path) dlopen(path.fileSystemRepresentation, RTLD_LAZY);
		authServiceClass = NSClassFromString(@"IGAuthService");
	}
	if (!authServiceClass) {
		SPKSideloadLog(@"IGAuthService not found; session persistence disabled");
		return;
	}

	Method persistMethod = class_getInstanceMethod(authServiceClass,
		NSSelectorFromString(@"persistAuthenticatedUsers"));
	if (persistMethod) {
		SPKOriginalPersistAuthenticatedUsers = (void (*)(id, SEL))method_setImplementation(
			persistMethod, (IMP)SPKPersistAuthenticatedUsers);
		SPKSideloadLog(@"Hooked IGAuthService persistAuthenticatedUsers for session persistence");
	} else {
		SPKSideloadLog(@"IGAuthService persistAuthenticatedUsers not found");
	}

	Method initMethod = class_getInstanceMethod(authServiceClass,
		NSSelectorFromString(@"initWithSessionData:"));
	if (initMethod) {
		SPKOriginalInitWithSessionData = (id (*)(id, SEL, id))method_setImplementation(
			initMethod, (IMP)SPKInitWithSessionData);
		SPKSideloadLog(@"Hooked IGAuthService initWithSessionData: for session persistence");
	} else {
		SPKSideloadLog(@"IGAuthService initWithSessionData: not found");
	}
}
