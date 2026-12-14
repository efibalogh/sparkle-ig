#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"
#import "../../Utils.h"

// * Restore account search
// Instagram can show a person in search as an account keyword: a search-term row with
// the person's name that opens a keyword results page, so reaching the profile takes two
// taps and Recent fills with keywords. A few MobileConfig gates decide whether people
// come back that way, and with the setting on Sparkle answers them as an account outside
// the rollout sees, so every person is Instagram's own account row again:
//
//   93548  ig_client_search_account_hcm_long_term_holdout
//          p0 is_ios_enabled. Off, the typeahead request no longer carries
//          enable_account_super_keywords, so the server sends plain account rows.
//   107472 ig_search_typeahead_allow_keyword_bootstrap
//          p0 enable. The keyword list cached on the device and matched while typing,
//          which brings people back as keywords before the server answers.
//   128484 ig_ios_search_recents_convert_acct_to_skw
//          p0 enabled. Turns accounts saved in Recent into keyword rows.
//   84367  ig_client_search_account_hcm_2025 (older builds, 410.1.0; gone by 453)
//          p1 ios_super_keywords_enabled, p20 ios_enable_super_keywords_in_recents.
//
// Each config is looked up by (config, index) at launch and skipped on a build without
// it. The server still orders the list, so keyword suggestions can rank above accounts
// on longer queries.

static NSString *const kSPKRestoreAccountSearchKey = @"interface_restore_account_search";

typedef struct {
    uint32_t config;
    uint32_t indexes[2];
    size_t count;
} SPKRestoreAccountSearchGate;

static SPKRestoreAccountSearchGate const kSPKRestoreAccountSearchGates[] = {
    {93548, {0}, 1},
    {107472, {0}, 1},
    {128484, {0}, 1},
    {84367, {1, 20}, 2},
};

// Registered regardless of the setting: the getters re-check it on every read, and it
// can be per account.
void SPKInstallRestoreAccountSearchHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSUInteger registered = 0;
        for (size_t i = 0; i < sizeof(kSPKRestoreAccountSearchGates) / sizeof(kSPKRestoreAccountSearchGates[0]); i++) {
            SPKRestoreAccountSearchGate const *gate = &kSPKRestoreAccountSearchGates[i];
            SPKMobileConfigParamSpec specs[2];
            unsigned long long params[2] = {0, 0};
            for (size_t p = 0; p < gate->count; p++)
                specs[p] = (SPKMobileConfigParamSpec){gate->indexes[p], SPKMobileConfigParamTypeBool};
            if (!SPKMobileConfigResolveParams(gate->config, specs, gate->count, params)) {
                SPKLog(@"RestoreAccountSearch", @"Config %u not in this build, skipped", gate->config);
                continue;
            }
            for (size_t p = 0; p < gate->count; p++)
                SPKLog(@"RestoreAccountSearch", @"Config %u param %u -> 0x%016llx forced false while on", gate->config,
                       gate->indexes[p], params[p]);
            for (size_t p = 0; p < gate->count; p++)
                SPKMobileConfigOverrideBool(params[p], kSPKRestoreAccountSearchKey, NO);
            registered++;
        }
        SPKLog(@"RestoreAccountSearch", @"Account keyword gates overridden: %lu of %lu configs (setting now %d)",
               (unsigned long)registered,
               (unsigned long)(sizeof(kSPKRestoreAccountSearchGates) / sizeof(kSPKRestoreAccountSearchGates[0])),
               [SPKUtils getBoolPref:kSPKRestoreAccountSearchKey]);
    });
}
