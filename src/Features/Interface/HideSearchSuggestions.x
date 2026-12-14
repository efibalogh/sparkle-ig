#import <objc/runtime.h>
#import <substrate.h>

#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"
#import "../../Utils.h"

// * Hide suggestions
// Search typeahead asks the server for result types by name, in the GraphQL input
// ITASXDTAsyncIgTypeaheadRequestData (IGXDTAsyncIgTypeaheadRequestData before 457):
//   requested_result_types = [KEYWORD, USER, HASHTAG]
// Keyword suggestions ("mosquito", "moscow") only come back while KEYWORD is listed, so
// with the setting on it is dropped from the dictionary the input serializes into
// (-[FBGraphQLInput toDictionary], shared by every GraphQL input), and the server answers
// with accounts and hashtags only. An input that asks for keywords alone is left as is
// (typing builds one per keystroke, but it is never sent).
//
// Popular keywords are also matched on the device while typing. Their gates are answered
// as with popular keywords switched off:
//   96254  ig_typeahead_latency  p0 first_char_enable_keywords_ios, p4 enable_popular_keyword_ios -> false
//   138980 ig_ios_search_unship_popular_kw_h2_26  p0 ios_disabled -> true
// Older builds (410.1.0) fetch keywords in a request of their own, sent beside the
// account one; it is switched off at its gate:
//   91675  ig_search_typeahead_gql  p8 enable_secondary_request -> false

static NSString *const kSPKHideSearchSuggestionsKey = @"interface_hide_search_suggestions";
static NSString *const kSPKHideSearchSuggestionsTypesKey = @"requested_result_types";
static NSString *const kSPKHideSearchSuggestionsKeyword = @"KEYWORD";

static Class SPKHideSearchSuggestionsRequestClass(void) {
    static Class cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = NSClassFromString(@"ITASXDTAsyncIgTypeaheadRequestData")
                  ?: NSClassFromString(@"IGXDTAsyncIgTypeaheadRequestData");
    });
    return cls;
}

static NSDictionary *SPKHideSearchSuggestionsFiltered(NSDictionary *dictionary) {
    NSArray *types = dictionary[kSPKHideSearchSuggestionsTypesKey];
    if (![types isKindOfClass:[NSArray class]] || ![types containsObject:kSPKHideSearchSuggestionsKeyword])
        return dictionary;
    NSMutableArray *kept = [types mutableCopy];
    [kept removeObject:kSPKHideSearchSuggestionsKeyword];
    if (kept.count == 0)
        return dictionary;
    NSMutableDictionary *filtered = [dictionary mutableCopy];
    filtered[kSPKHideSearchSuggestionsTypesKey] = [kept copy];
    return [filtered copy];
}

static id (*orig_toDictionary)(id, SEL);
static id replaced_toDictionary(id self, SEL _cmd) {
    id dictionary = orig_toDictionary(self, _cmd);
    Class requestClass = SPKHideSearchSuggestionsRequestClass();
    if (!requestClass || ![self isKindOfClass:requestClass])
        return dictionary;
    if (![dictionary isKindOfClass:[NSDictionary class]]) {
        SPKLog(@"HideSearchSuggestions", @"typeahead request serialized to %@, not a dictionary", [dictionary class]);
        return dictionary;
    }
    BOOL enabled = [SPKUtils getBoolPref:kSPKHideSearchSuggestionsKey];
    NSDictionary *result = enabled ? SPKHideSearchSuggestionsFiltered(dictionary) : dictionary;
    if (result != dictionary) {
        static dispatch_once_t loggedOnce;
        dispatch_once(&loggedOnce, ^{
            SPKLog(@"HideSearchSuggestions", @"Typeahead requests no longer ask for keywords (%@)",
                   [[result valueForKey:kSPKHideSearchSuggestionsTypesKey] componentsJoinedByString:@","]);
        });
    }
    return result;
}

// Installed regardless of the setting: it can be per account, so it is read at call time.
void SPKInstallHideSearchSuggestionsHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class input = NSClassFromString(@"FBGraphQLInput");
        BOOL hooked = NO;
        if (input && SPKHideSearchSuggestionsRequestClass() &&
            class_getInstanceMethod(input, NSSelectorFromString(@"toDictionary"))) {
            MSHookMessageEx(input, NSSelectorFromString(@"toDictionary"), (IMP)replaced_toDictionary, (IMP *)&orig_toDictionary);
            hooked = YES;
        }
        SPKMobileConfigParamSpec const latencySpecs[] = {{0, SPKMobileConfigParamTypeBool}, {4, SPKMobileConfigParamTypeBool}};
        unsigned long long latency[2] = {0, 0};
        if (SPKMobileConfigResolveParams(96254, latencySpecs, 2, latency)) {
            SPKMobileConfigOverrideBool(latency[0], kSPKHideSearchSuggestionsKey, NO);
            SPKMobileConfigOverrideBool(latency[1], kSPKHideSearchSuggestionsKey, NO);
        } else {
            SPKLog(@"HideSearchSuggestions", @"Config 96254 not in this build, skipped");
        }
        SPKMobileConfigParamSpec const unshipSpec[] = {{0, SPKMobileConfigParamTypeBool}};
        unsigned long long unship[1] = {0};
        if (SPKMobileConfigResolveParams(138980, unshipSpec, 1, unship))
            SPKMobileConfigOverrideBool(unship[0], kSPKHideSearchSuggestionsKey, YES);
        else
            SPKLog(@"HideSearchSuggestions", @"Config 138980 not in this build, skipped");
        SPKMobileConfigParamSpec const secondarySpec[] = {{8, SPKMobileConfigParamTypeBool}};
        unsigned long long secondary[1] = {0};
        if (SPKMobileConfigResolveParams(91675, secondarySpec, 1, secondary))
            SPKMobileConfigOverrideBool(secondary[0], kSPKHideSearchSuggestionsKey, NO);
        else
            SPKLog(@"HideSearchSuggestions", @"Config 91675 not in this build, skipped");
        SPKLog(@"HideSearchSuggestions", @"toDictionary hook %@ (request class %@)", hooked ? @"installed" : @"skipped",
               NSStringFromClass(SPKHideSearchSuggestionsRequestClass()));
    });
}
