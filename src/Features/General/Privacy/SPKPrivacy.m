#import "SPKPrivacy.h"

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdatomic.h>

#import "../../../App/SPKStabilityGuard.h"
#import "../../../Shared/i18n/SPKStrings.h"
#import "../../../Utils.h"
#import "SPKPrivacyHooks.h"

NSString *const kSPKPrivacyTelemetryKey = @"general_block_telemetry";
NSString *const kSPKPrivacyAnalyticsUploadsKey = @"general_block_analytics_upload";
NSString *const kSPKPrivacyPerformanceLogsKey = @"general_block_performance_logs";
NSString *const kSPKPrivacyCrashDiagnosticsKey = @"general_block_crash_diagnostics";
NSString *const kSPKPrivacyBugReportsKey = @"general_block_bug_reports";
NSString *const kSPKPrivacyAttributionKey = @"general_block_attribution";
NSString *const kSPKPrivacyQPLCoreKey = @"general_block_qpl_core";
NSString *const kSPKPrivacyMetaTelemetryKey = @"general_block_meta_telemetry";
NSString *const kSPKPrivacyAdRequestsKey = @"general_block_ad_requests";

static NSString *_Nullable SPKPrivacyKeyForCategory(int category) {
    switch (category) {
        case SPKPrivacyCategoryTelemetry: return kSPKPrivacyTelemetryKey;
        case SPKPrivacyCategoryAnalyticsUploads: return kSPKPrivacyAnalyticsUploadsKey;
        case SPKPrivacyCategoryPerformanceLogs: return kSPKPrivacyPerformanceLogsKey;
        case SPKPrivacyCategoryCrashDiagnostics: return kSPKPrivacyCrashDiagnosticsKey;
        case SPKPrivacyCategoryBugReports: return kSPKPrivacyBugReportsKey;
        case SPKPrivacyCategoryAttribution: return kSPKPrivacyAttributionKey;
        case SPKPrivacyCategoryQPLCore: return kSPKPrivacyQPLCoreKey;
        case SPKPrivacyCategoryMetaTelemetry: return kSPKPrivacyMetaTelemetryKey;
        case SPKPrivacyCategoryAdRequests: return kSPKPrivacyAdRequestsKey;
        default: return nil;
    }
}

BOOL SPKPrivacyCategoryEnabled(SPKPrivacyCategory category) {
    NSString *key = SPKPrivacyKeyForCategory((int)category);
    if (key.length == 0)
        return NO;
    // Launch-critical hooks can run before feature defaults are registered, so
    // an unset key has to read as the default-on switch rather than NO.
    id value = SPKPreferenceObjectForKey(key);
    return value ? [value boolValue] : YES;
}

int spk_privacy_telemetry_blocked(int category) {
    if (category < SPKPrivacyCategoryTelemetry || category > SPKPrivacyCategoryAdRequests)
        return 0;
    return SPKPrivacyCategoryEnabled((SPKPrivacyCategory)category) ? 1 : 0;
}

static BOOL SPKPrivacyBlockingSuppressed(void) {
    return [SPKUtils getBoolPref:@"tools_disable_all"] || SPKStabilityGuardIsSafeStartupMode();
}

static _Atomic int sSPKPrivacyQPLEnabled = 1;

void SPKPrivacyRefreshQPLGate(void) {
    BOOL enabled = !SPKPrivacyBlockingSuppressed() &&
                   SPKPrivacyCategoryEnabled(SPKPrivacyCategoryQPLCore);
    atomic_store_explicit(&sSPKPrivacyQPLEnabled, enabled ? 1 : 0, memory_order_relaxed);
}

int spk_privacy_qpl_gate(int index) {
    (void)index;
    return atomic_load_explicit(&sSPKPrivacyQPLEnabled, memory_order_relaxed);
}

#pragma mark - URL filtering

typedef void (^SPKPrivacyNetCompletion)(NSData *, NSURLResponse *, NSError *);

static NSURLSessionDataTask *(*sSPKPrivacyOrigDataTaskWithRequest)(id, SEL, NSURLRequest *, SPKPrivacyNetCompletion);
static NSURLSessionDataTask *(*sSPKPrivacyOrigDataTaskWithURL)(id, SEL, NSURL *, SPKPrivacyNetCompletion);
static NSURLSessionDataTask *(*sSPKPrivacyOrigDataTaskWithRequestPlain)(id, SEL, NSURLRequest *);
static NSURLSessionDataTask *(*sSPKPrivacyOrigDataTaskWithURLPlain)(id, SEL, NSURL *);
static void (*sSPKPrivacyOrigTaskResume)(id, SEL);
static id (*sSPKPrivacyOrigTigonStartRequest)(id, SEL, id, id, id);

static BOOL SPKPrivacyIsMetaTelemetryURL(NSURL *url) {
    NSString *rawHost = url.host;
    if (!rawHost.length)
        return NO;
    NSString *host = rawHost.lowercaseString;
    if (![host hasSuffix:@"facebook.com"])
        return NO;
    NSString *path = (url.path ?: @"").lowercaseString;
    if ([host isEqualToString:@"api.facebook.com"])
        return [path hasPrefix:@"/health_check"];
    if ([host isEqualToString:@"graph.facebook.com"]) {
        if ([path containsString:@"/activities"])
            return YES;
        if ([path containsString:@"/mobile_sdk_gk"])
            return YES;
        if ([path containsString:@"/app_events"])
            return YES;
        if ([path containsString:@"/sdk_events"])
            return YES;
        if ([path containsString:@"/124024574287414"])
            return YES;
        return NO;
    }
    if ([host isEqualToString:@"an.facebook.com"] ||
        [host isEqualToString:@"pixel.facebook.com"])
        return YES;
    if (([host isEqualToString:@"www.facebook.com"] ||
         [host isEqualToString:@"m.facebook.com"]) &&
        ([path isEqualToString:@"/tr"] || [path hasPrefix:@"/tr/"]))
        return YES;
    return NO;
}

static BOOL SPKPrivacyBlockMetaURL(NSURL *url) {
    if (!SPKPrivacyIsMetaTelemetryURL(url))
        return NO;
    return spk_privacy_telemetry_blocked(SPKPrivacyCategoryMetaTelemetry) ? YES : NO;
}

static NSError *SPKPrivacyBlockedRequestError(void) {
    return [NSError errorWithDomain:NSURLErrorDomain
                               code:NSURLErrorCancelled
                           userInfo:@{
                               NSLocalizedDescriptionKey : SPKL(@"DATA_PRIVACY_BLOCKED_REQUEST_MESSAGE")
                           }];
}

static NSURLRequest *SPKPrivacyBlankRequest(void) {
    return [NSURLRequest requestWithURL:[NSURL URLWithString:@"about:blank"]];
}

static NSURL *SPKPrivacyBlankURL(void) {
    return [NSURL URLWithString:@"about:blank"];
}

static NSURLSessionDataTask *SPKPrivacyDataTaskWithRequestCompletion(id self, SEL _cmd,
                                                                     NSURLRequest *request,
                                                                     SPKPrivacyNetCompletion completion) {
    if (SPKPrivacyBlockMetaURL(request.URL)) {
        SPKPrivacyNetCompletion noop = ^(__unused NSData *d, __unused NSURLResponse *r, __unused NSError *e) {};
        NSURLSessionDataTask *task = sSPKPrivacyOrigDataTaskWithRequest
            ? sSPKPrivacyOrigDataTaskWithRequest(self, _cmd, SPKPrivacyBlankRequest(), noop) : nil;
        if (completion) {
            NSError *err = SPKPrivacyBlockedRequestError();
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                completion(nil, nil, err);
            });
        }
        return task;
    }
    return sSPKPrivacyOrigDataTaskWithRequest
        ? sSPKPrivacyOrigDataTaskWithRequest(self, _cmd, request, completion) : nil;
}

static NSURLSessionDataTask *SPKPrivacyDataTaskWithURLCompletion(id self, SEL _cmd, NSURL *url,
                                                                 SPKPrivacyNetCompletion completion) {
    if (SPKPrivacyBlockMetaURL(url)) {
        SPKPrivacyNetCompletion noop = ^(__unused NSData *d, __unused NSURLResponse *r, __unused NSError *e) {};
        NSURLSessionDataTask *task = sSPKPrivacyOrigDataTaskWithURL
            ? sSPKPrivacyOrigDataTaskWithURL(self, _cmd, SPKPrivacyBlankURL(), noop) : nil;
        if (completion) {
            NSError *err = SPKPrivacyBlockedRequestError();
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                completion(nil, nil, err);
            });
        }
        return task;
    }
    return sSPKPrivacyOrigDataTaskWithURL
        ? sSPKPrivacyOrigDataTaskWithURL(self, _cmd, url, completion) : nil;
}

static NSURLSessionDataTask *SPKPrivacyDataTaskWithRequest(id self, SEL _cmd, NSURLRequest *request) {
    if (SPKPrivacyBlockMetaURL(request.URL)) {
        return sSPKPrivacyOrigDataTaskWithRequestPlain
            ? sSPKPrivacyOrigDataTaskWithRequestPlain(self, _cmd, SPKPrivacyBlankRequest()) : nil;
    }
    return sSPKPrivacyOrigDataTaskWithRequestPlain
        ? sSPKPrivacyOrigDataTaskWithRequestPlain(self, _cmd, request) : nil;
}

static NSURLSessionDataTask *SPKPrivacyDataTaskWithURL(id self, SEL _cmd, NSURL *url) {
    if (SPKPrivacyBlockMetaURL(url)) {
        return sSPKPrivacyOrigDataTaskWithURLPlain
            ? sSPKPrivacyOrigDataTaskWithURLPlain(self, _cmd, SPKPrivacyBlankURL()) : nil;
    }
    return sSPKPrivacyOrigDataTaskWithURLPlain
        ? sSPKPrivacyOrigDataTaskWithURLPlain(self, _cmd, url) : nil;
}

static void SPKPrivacyTaskResume(id self, SEL _cmd) {
    NSURLSessionTask *task = (NSURLSessionTask *)self;
    NSURLRequest *request = task.originalRequest ?: task.currentRequest;
    if (SPKPrivacyBlockMetaURL(request.URL)) {
        [task cancel];
        return;
    }
    if (sSPKPrivacyOrigTaskResume)
        sSPKPrivacyOrigTaskResume(self, _cmd);
}

static NSURL *SPKPrivacyURLFromObject(id obj, int depth) {
    if (!obj || depth > 3)
        return nil;
    if ([obj isKindOfClass:[NSURL class]])
        return (NSURL *)obj;
    if ([obj isKindOfClass:[NSURLRequest class]])
        return [(NSURLRequest *)obj URL];
    if ([obj isKindOfClass:[NSString class]])
        return [NSURL URLWithString:(NSString *)obj];
    const char *names[] = {"URL", "url", "URLString", "urlString",
                           "requestURL", "originalURL", "request"};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
        SEL sel = sel_registerName(names[i]);
        if ([obj respondsToSelector:sel]) {
            id value = ((id (*)(id, SEL))objc_msgSend)(obj, sel);
            NSURL *url = SPKPrivacyURLFromObject(value, depth + 1);
            if (url)
                return url;
        }
    }
    return nil;
}

static BOOL SPKPrivacyIsTigonTelemetryURL(NSURL *url) {
    NSString *host = url.host.lowercaseString;
    if (![host isEqualToString:@"i.instagram.com"])
        return NO;
    NSString *path = url.path ?: @"";
    return [path isEqualToString:@"/api/v1/clips/write_seen_state/"] ||
           [path isEqualToString:@"/api/v1/creatives/write_device_capabilities/"] ||
           [path isEqualToString:@"/api/v1/accounts/process_contact_point_signals/"] ||
           [path isEqualToString:@"/api/v2/media/seen/"] ||
           [path isEqualToString:@"/api/v1/clips/write_seen_state"] ||
           [path isEqualToString:@"/api/v1/creatives/write_device_capabilities"] ||
           [path isEqualToString:@"/api/v1/accounts/process_contact_point_signals"] ||
           [path isEqualToString:@"/api/v2/media/seen"];
}

static BOOL SPKPrivacyIsTigonAdURL(NSURL *url) {
    NSString *host = url.host.lowercaseString;
    if (![host isEqualToString:@"i.instagram.com"])
        return NO;
    NSString *path = url.path ?: @"";
    return [path isEqualToString:@"/api/v1/ads/async_ads/"] ||
           [path isEqualToString:@"/api/v1/ads/async_ads"];
}

static id SPKPrivacyTigonStartRequest(id self, SEL _cmd, id request, id policy, id callbacks) {
    NSURL *url = SPKPrivacyURLFromObject(request, 0);
    if (url) {
        if (SPKPrivacyIsTigonTelemetryURL(url) &&
            spk_privacy_telemetry_blocked(SPKPrivacyCategoryTelemetry))
            return nil;
        if (SPKPrivacyIsTigonAdURL(url) &&
            spk_privacy_telemetry_blocked(SPKPrivacyCategoryAdRequests))
            return nil;
    }
    return sSPKPrivacyOrigTigonStartRequest
        ? sSPKPrivacyOrigTigonStartRequest(self, _cmd, request, policy, callbacks) : nil;
}

#pragma mark - Install

static void SPKPrivacySwizzleInstanceMethod(Class cls, const char *name, void *replacement,
                                            void **originalSlot) {
    if (!cls)
        return;
    SEL wanted = sel_registerName(name);
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    Method found = NULL;
    for (unsigned int i = 0; i < count; i++) {
        if (sel_isEqual(method_getName(methods[i]), wanted)) {
            found = methods[i];
            break;
        }
    }
    free(methods);
    if (!found)
        found = class_getInstanceMethod(cls, wanted);
    if (!found)
        return;
    *originalSlot = (void *)method_getImplementation(found);
    method_setImplementation(found, (IMP)replacement);
}

static void SPKPrivacyInstallTelemetryHooks(void) {
    size_t count = sizeof(kSPKPrivacyHookSpecs) / sizeof(kSPKPrivacyHookSpecs[0]);
    for (size_t i = 0; i < count; i++) {
        const SPKPrivacyHookSpec *spec = &kSPKPrivacyHookSpecs[i];
        Class cls = objc_getClass(spec->cls);
        if (cls)
            SPKPrivacySwizzleInstanceMethod(cls, spec->sel, spec->hook, spec->orig);
    }
    Class session = objc_getClass("NSURLSession");
    if (session) {
        SPKPrivacySwizzleInstanceMethod(session, "dataTaskWithRequest:completionHandler:",
                                        (void *)SPKPrivacyDataTaskWithRequestCompletion,
                                        (void **)&sSPKPrivacyOrigDataTaskWithRequest);
        SPKPrivacySwizzleInstanceMethod(session, "dataTaskWithURL:completionHandler:",
                                        (void *)SPKPrivacyDataTaskWithURLCompletion,
                                        (void **)&sSPKPrivacyOrigDataTaskWithURL);
        SPKPrivacySwizzleInstanceMethod(session, "dataTaskWithRequest:",
                                        (void *)SPKPrivacyDataTaskWithRequest,
                                        (void **)&sSPKPrivacyOrigDataTaskWithRequestPlain);
        SPKPrivacySwizzleInstanceMethod(session, "dataTaskWithURL:",
                                        (void *)SPKPrivacyDataTaskWithURL,
                                        (void **)&sSPKPrivacyOrigDataTaskWithURLPlain);
    }
    Class task = objc_getClass("NSURLSessionTask");
    if (task) {
        SPKPrivacySwizzleInstanceMethod(task, "resume", (void *)SPKPrivacyTaskResume,
                                        (void **)&sSPKPrivacyOrigTaskResume);
    }
    Class tigon = objc_getClass("IGTigonNetworkLayer");
    if (tigon) {
        SPKPrivacySwizzleInstanceMethod(tigon, "startRequest:policy:callbacks:",
                                        (void *)SPKPrivacyTigonStartRequest,
                                        (void **)&sSPKPrivacyOrigTigonStartRequest);
    }
}

void SPKInstallPrivacyHooks(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKPrivacyRefreshQPLGate();
        SPKPrivacyInstallTelemetryHooks();
    });
}
