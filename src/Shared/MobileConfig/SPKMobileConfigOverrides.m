#import "SPKMobileConfigOverrides.h"

#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
#import <objc/runtime.h>
#import <stdatomic.h>
#import <substrate.h>

#import "../../Utils.h"

// MARK: - Parameter table

// One 40-byte row per parameter:
//   u32 version, u32 flags, u32 version, u32 flags, u32 param index,
//   u16 group, u16 param index, u16 slot, u16 type, u32, u32, u32 config number.
// The config number ends the row (word 9), the specifier is words 5 and 6.
// The full ID that getBool: and friends take is
//   (0x80 | type) << 48 | group << 32 | param index << 16 | slot.
typedef struct {
    unsigned long long param;
    uint16_t type;
    uint16_t group;
    NSUInteger matches;
    BOOL conflict;
} SPKMCParamLookup;

static void SPKMCScanRows(const uint8_t *data, size_t size, uint32_t config, const SPKMobileConfigParamSpec *specs,
                          size_t count, SPKMCParamLookup *lookups) {
    if (!data || size < 40)
        return;
    const uint32_t *words = (const uint32_t *)data;
    size_t wordCount = size / sizeof(uint32_t);
    for (size_t k = 9; k < wordCount; k++) {
        if (words[k] != config)
            continue;
        const uint32_t *row = words + k - 9;
        if (row[0] != row[2])
            continue;
        uint32_t index = row[4];
        const uint16_t *specifier = (const uint16_t *)(row + 5);
        uint16_t group = specifier[0], rowIndex = specifier[1], slot = specifier[2], type = specifier[3];
        if (rowIndex != index || type < 1 || type > 4)
            continue;
        for (size_t i = 0; i < count; i++) {
            if (specs[i].index != index)
                continue;
            unsigned long long param = ((unsigned long long)(0x80 | type) << 48) |
                                       ((unsigned long long)group << 32) | ((unsigned long long)index << 16) | slot;
            if (lookups[i].matches && lookups[i].param != param)
                lookups[i].conflict = YES;
            lookups[i].param = param;
            lookups[i].type = type;
            lookups[i].group = group;
            lookups[i].matches++;
        }
    }
}

// Returns how many parameters were written. Unless `partial`, that is all or none.
static NSUInteger SPKMCResolve(uint32_t config, const SPKMobileConfigParamSpec *specs, size_t count,
                               unsigned long long *outParams, BOOL partial) {
    if (!specs || !outParams || count == 0)
        return 0;
    for (size_t i = 0; i < count; i++)
        outParams[i] = 0;
    SPKMCParamLookup *lookups = (SPKMCParamLookup *)calloc(count, sizeof(SPKMCParamLookup));
    if (!lookups)
        return 0;

    // The table ships in the shared framework; the main executable is scanned
    // too in case a build moves it.
    uint32_t imageCount = _dyld_image_count();
    for (uint32_t i = 0; i < imageCount; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name)
            continue;
        BOOL isShared = strstr(name, "/FBSharedFramework.framework/FBSharedFramework") != NULL;
        BOOL isMain = i == 0 && strstr(name, ".app/") != NULL;
        if (!isShared && !isMain)
            continue;
        const struct mach_header_64 *header = (const struct mach_header_64 *)_dyld_get_image_header(i);
        unsigned long size = 0;
        const uint8_t *data = getsectiondata(header, "__DATA_CONST", "__const", &size);
        SPKMCScanRows(data, size, config, specs, count, lookups);
        data = getsectiondata(header, "__TEXT", "__const", &size);
        SPKMCScanRows(data, size, config, specs, count, lookups);
    }

    // Every parameter of one config shares a group; the first one found sets it.
    uint16_t group = 0;
    for (size_t i = 0; i < count; i++) {
        if (lookups[i].matches) {
            group = lookups[i].group;
            break;
        }
    }
    NSUInteger resolved = 0;
    for (size_t i = 0; i < count; i++) {
        SPKMCParamLookup lookup = lookups[i];
        if (!lookup.matches || lookup.conflict || lookup.type != specs[i].type || lookup.group != group) {
            SPKLog(@"MobileConfig", @"Config %u param %u not resolved (%lu rows%@, type %u, expected %u)", config,
                   specs[i].index, (unsigned long)lookup.matches, lookup.conflict ? @", conflicting" : @"",
                   lookup.type, specs[i].type);
            lookups[i].param = 0;
        } else {
            resolved++;
        }
    }
    if (!partial && resolved != count)
        resolved = 0;
    for (size_t i = 0; resolved && i < count; i++) {
        if (!lookups[i].param)
            continue;
        outParams[i] = lookups[i].param;
        SPKLog(@"MobileConfig", @"Config %u param %u: 0x%016llx", config, specs[i].index, lookups[i].param);
    }
    free(lookups);
    return resolved;
}

BOOL SPKMobileConfigResolveParams(uint32_t config, const SPKMobileConfigParamSpec *specs, size_t count,
                                  unsigned long long *outParams) {
    return SPKMCResolve(config, specs, count, outParams, NO) > 0;
}

NSUInteger SPKMobileConfigResolveAvailableParams(uint32_t config, const SPKMobileConfigParamSpec *specs, size_t count,
                                                 unsigned long long *outParams) {
    return SPKMCResolve(config, specs, count, outParams, YES);
}

// MARK: - Override registry

// A fixed array scanned without a lock. Entries are written before the count is
// published and never change afterwards. Every MobileConfig read Instagram makes
// comes through here, so a small bitmap keyed by the parameter's slot turns away
// almost all of them before the scan.
#define SPK_MC_MAX_OVERRIDES 96

typedef struct {
    unsigned long long param;
    __unsafe_unretained NSString *prefKey;
    // Set for a menu preference: the override applies while the string
    // preference equals it. Nil for a switch preference.
    __unsafe_unretained NSString *mode;
    SPKMobileConfigParamType type;
    BOOL boolValue;
    long long intValue;
    double doubleValue;
} SPKMCOverride;

static SPKMCOverride sSPKMCOverrides[SPK_MC_MAX_OVERRIDES];
static _Atomic size_t sSPKMCOverrideCount = 0;

static _Atomic uint64_t sSPKMCSlotFilter[16];
static inline _Atomic uint64_t *SPKMCFilterWord(unsigned long long param) {
    return &sSPKMCSlotFilter[(param >> 6) & 15];
}
static inline uint64_t SPKMCFilterBit(unsigned long long param) {
    return 1ULL << (param & 63);
}

// Logs each override the first time it is read and whenever its preference flips,
// so a device log shows which gates Instagram actually reads, without a line per read.
static _Atomic int8_t sSPKMCLoggedState[SPK_MC_MAX_OVERRIDES];
static void SPKMCLogReadState(size_t index, const SPKMCOverride *entry, BOOL active) {
    int8_t state = active ? 2 : 1;
    if (atomic_exchange_explicit(&sSPKMCLoggedState[index], state, memory_order_relaxed) == state)
        return;
    NSString *value = entry->boolValue ? @"overridden to true" : @"overridden to false";
    if (entry->type == SPKMobileConfigParamTypeDouble)
        value = [NSString stringWithFormat:@"overridden to %g", entry->doubleValue];
    else if (entry->type == SPKMobileConfigParamTypeInt)
        value = [NSString stringWithFormat:@"overridden to %lld", entry->intValue];
    SPKLog(@"MobileConfig", @"Read 0x%016llx: %@ (%@)", entry->param,
           active ? value : @"preference off, Instagram's value", entry->prefKey);
}

#if SPK_DEV
// Once per overridden parameter, what Instagram would have answered on its own:
// shows which gate is closed for the account. One wrapped getter can call another,
// which would answer with the override, so overrides are off during the call.
static _Atomic bool sSPKMCLoggedOriginal[SPK_MC_MAX_OVERRIDES];
static __thread BOOL sSPKMCReadingOriginal;
static void SPKMCLogOriginal(const SPKMCOverride *entry, long long (^original)(void)) {
    if (atomic_exchange_explicit(&sSPKMCLoggedOriginal[entry - sSPKMCOverrides], true, memory_order_relaxed))
        return;
    sSPKMCReadingOriginal = YES;
    long long value = original();
    sSPKMCReadingOriginal = NO;
    SPKLog(@"MobileConfig", @"Instagram's real value for 0x%016llx (param %llu): %lld (%@)", entry->param,
           (entry->param >> 16) & 0xffff, value, entry->prefKey);
}
#else
#define SPKMCLogOriginal(entry, ...) ((void)0)
#endif

static const SPKMCOverride *SPKMCActiveOverride(unsigned long long param, SPKMobileConfigParamType type) {
    if (!(atomic_load_explicit(SPKMCFilterWord(param), memory_order_acquire) & SPKMCFilterBit(param)))
        return NULL;
#if SPK_DEV
    if (sSPKMCReadingOriginal)
        return NULL;
#endif
    size_t count = atomic_load_explicit(&sSPKMCOverrideCount, memory_order_acquire);
    for (size_t i = 0; i < count; i++) {
        const SPKMCOverride *entry = &sSPKMCOverrides[i];
        // The parameter is compared first so preferences are read only for the
        // overridden parameters, never on the hot path of every other read.
        if (entry->param != param || entry->type != type)
            continue;
        BOOL active = entry->mode ? [[SPKUtils getStringPref:entry->prefKey] isEqualToString:entry->mode]
                                  : [SPKUtils getBoolPref:entry->prefKey];
        SPKMCLogReadState(i, entry, active);
        if (active)
            return entry;
    }
    return NULL;
}

// MARK: - Getter hooks

static BOOL SPKMCClassOwnsMethod(Class cls, SEL selector) {
    BOOL owns = NO;
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    for (unsigned int i = 0; i < count; i++) {
        if (method_getName(methods[i]) == selector) {
            owns = YES;
            break;
        }
    }
    free(methods);
    return owns;
}

typedef NS_ENUM(NSInteger, SPKMCReadShape) {
    SPKMCReadShapePlain,              // getX:(param)
    SPKMCReadShapeDefault,            // getX:(param) withDefault:(value)
    SPKMCReadShapeOptions,            // getX:(param) withOptions:(options)
    SPKMCReadShapeOptionsAndDefault,  // getX:(param) withOptions:(options) withDefault:(value)
};

static id SPKMCBoolBlock(SPKMCReadShape shape, SEL sel, IMP *orig) {
    switch (shape) {
    case SPKMCReadShapePlain:
        return ^BOOL(id self, unsigned long long param) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeBool);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((BOOL (*)(id, SEL, unsigned long long))*orig)(self, sel, param);
                });
                return entry->boolValue;
            }
            return ((BOOL (*)(id, SEL, unsigned long long))*orig)(self, sel, param);
        };
    case SPKMCReadShapeDefault:
        return ^BOOL(id self, unsigned long long param, BOOL fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeBool);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((BOOL (*)(id, SEL, unsigned long long, BOOL))*orig)(self, sel, param, fallback);
                });
                return entry->boolValue;
            }
            return ((BOOL (*)(id, SEL, unsigned long long, BOOL))*orig)(self, sel, param, fallback);
        };
    case SPKMCReadShapeOptions:
        return ^BOOL(id self, unsigned long long param, id options) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeBool);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((BOOL (*)(id, SEL, unsigned long long, id))*orig)(self, sel, param, options);
                });
                return entry->boolValue;
            }
            return ((BOOL (*)(id, SEL, unsigned long long, id))*orig)(self, sel, param, options);
        };
    case SPKMCReadShapeOptionsAndDefault:
        return ^BOOL(id self, unsigned long long param, id options, BOOL fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeBool);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((BOOL (*)(id, SEL, unsigned long long, id, BOOL))*orig)(self, sel, param, options, fallback);
                });
                return entry->boolValue;
            }
            return ((BOOL (*)(id, SEL, unsigned long long, id, BOOL))*orig)(self, sel, param, options, fallback);
        };
    }
    return nil;
}

static id SPKMCDoubleBlock(SPKMCReadShape shape, SEL sel, IMP *orig) {
    switch (shape) {
    case SPKMCReadShapePlain:
        return ^double(id self, unsigned long long param) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeDouble);
            if (entry)
                return entry->doubleValue;
            return ((double (*)(id, SEL, unsigned long long))*orig)(self, sel, param);
        };
    case SPKMCReadShapeDefault:
        return ^double(id self, unsigned long long param, double fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeDouble);
            if (entry)
                return entry->doubleValue;
            return ((double (*)(id, SEL, unsigned long long, double))*orig)(self, sel, param, fallback);
        };
    case SPKMCReadShapeOptions:
        return ^double(id self, unsigned long long param, id options) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeDouble);
            if (entry)
                return entry->doubleValue;
            return ((double (*)(id, SEL, unsigned long long, id))*orig)(self, sel, param, options);
        };
    case SPKMCReadShapeOptionsAndDefault:
        return ^double(id self, unsigned long long param, id options, double fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeDouble);
            if (entry)
                return entry->doubleValue;
            return ((double (*)(id, SEL, unsigned long long, id, double))*orig)(self, sel, param, options, fallback);
        };
    }
    return nil;
}

static id SPKMCIntBlock(SPKMCReadShape shape, SEL sel, IMP *orig) {
    switch (shape) {
    case SPKMCReadShapePlain:
        return ^long long(id self, unsigned long long param) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeInt);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((long long (*)(id, SEL, unsigned long long))*orig)(self, sel, param);
                });
                return entry->intValue;
            }
            return ((long long (*)(id, SEL, unsigned long long))*orig)(self, sel, param);
        };
    case SPKMCReadShapeDefault:
        return ^long long(id self, unsigned long long param, long long fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeInt);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((long long (*)(id, SEL, unsigned long long, long long))*orig)(self, sel, param, fallback);
                });
                return entry->intValue;
            }
            return ((long long (*)(id, SEL, unsigned long long, long long))*orig)(self, sel, param, fallback);
        };
    case SPKMCReadShapeOptions:
        return ^long long(id self, unsigned long long param, id options) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeInt);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((long long (*)(id, SEL, unsigned long long, id))*orig)(self, sel, param, options);
                });
                return entry->intValue;
            }
            return ((long long (*)(id, SEL, unsigned long long, id))*orig)(self, sel, param, options);
        };
    case SPKMCReadShapeOptionsAndDefault:
        return ^long long(id self, unsigned long long param, id options, long long fallback) {
            const SPKMCOverride *entry = SPKMCActiveOverride(param, SPKMobileConfigParamTypeInt);
            if (entry) {
                SPKMCLogOriginal(entry, ^long long {
                    return ((long long (*)(id, SEL, unsigned long long, id, long long))*orig)(self, sel, param, options, fallback);
                });
                return entry->intValue;
            }
            return ((long long (*)(id, SEL, unsigned long long, id, long long))*orig)(self, sel, param, options, fallback);
        };
    }
    return nil;
}

// Every MobileConfig context class Instagram reads through, and every getter
// variant each one implements itself (an inherited one is covered by its
// superclass), so no read path sees the server value while another sees the
// override. The integer getters are wrapped separately, only once a feature
// overrides an integer.
static void SPKMCInstallReadHooks(BOOL ints) {
    NSArray<NSString *> *classNames = @[
        @"IGMobileConfigUserSessionContextManager",
        @"IGMobileConfigSessionlessContextManager",
        @"IGMobileConfigContextManager",
        @"FBMobileConfigUserSessionContextManager",
        @"FBMobileConfigSessionlessContextManager",
        @"FBMobileConfigContextManager",
        @"FBMobileConfigContextObjcImpl",
    ];
    struct {
        const char *selector;
        SPKMCReadShape shape;
        SPKMobileConfigParamType type;
    } const getters[] = {
        {"getBool:", SPKMCReadShapePlain, SPKMobileConfigParamTypeBool},
        {"getBoolWithoutLogging:", SPKMCReadShapePlain, SPKMobileConfigParamTypeBool},
        {"getBool:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeBool},
        {"getBoolWithoutLogging:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeBool},
        {"getBool:withOptions:", SPKMCReadShapeOptions, SPKMobileConfigParamTypeBool},
        {"getBool:withOptions:withDefault:", SPKMCReadShapeOptionsAndDefault, SPKMobileConfigParamTypeBool},
        {"getDouble:", SPKMCReadShapePlain, SPKMobileConfigParamTypeDouble},
        {"getDoubleWithoutLogging:", SPKMCReadShapePlain, SPKMobileConfigParamTypeDouble},
        {"getDouble:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeDouble},
        {"getDoubleWithoutLogging:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeDouble},
        {"getDouble:withOptions:", SPKMCReadShapeOptions, SPKMobileConfigParamTypeDouble},
        {"getDouble:withOptions:withDefault:", SPKMCReadShapeOptionsAndDefault, SPKMobileConfigParamTypeDouble},
        {"getInt64:", SPKMCReadShapePlain, SPKMobileConfigParamTypeInt},
        {"getInt64WithoutLogging:", SPKMCReadShapePlain, SPKMobileConfigParamTypeInt},
        {"getInt64:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeInt},
        {"getInt64WithoutLogging:withDefault:", SPKMCReadShapeDefault, SPKMobileConfigParamTypeInt},
        {"getInt64:withOptions:", SPKMCReadShapeOptions, SPKMobileConfigParamTypeInt},
        {"getInt64:withOptions:withDefault:", SPKMCReadShapeOptionsAndDefault, SPKMobileConfigParamTypeInt},
    };

    NSUInteger hooked = 0;
    for (NSString *className in classNames) {
        Class cls = NSClassFromString(className);
        if (!cls)
            continue;
        for (size_t i = 0; i < sizeof(getters) / sizeof(getters[0]); i++) {
            if ((getters[i].type == SPKMobileConfigParamTypeInt) != ints)
                continue;
            SEL sel = sel_registerName(getters[i].selector);
            if (!SPKMCClassOwnsMethod(cls, sel))
                continue;
            // Each hook keeps its own original; the slot lives as long as the process.
            IMP *orig = (IMP *)calloc(1, sizeof(IMP));
            // Seed the slot before hooking: the replacement goes live before
            // MSHookMessageEx writes the original back, and a background
            // reader landing in that gap would otherwise call a NULL IMP.
            // The class owns the method, so this is the exact original.
            *orig = method_getImplementation(class_getInstanceMethod(cls, sel));
            id block = nil;
            if (getters[i].type == SPKMobileConfigParamTypeDouble)
                block = SPKMCDoubleBlock(getters[i].shape, sel, orig);
            else if (getters[i].type == SPKMobileConfigParamTypeInt)
                block = SPKMCIntBlock(getters[i].shape, sel, orig);
            else
                block = SPKMCBoolBlock(getters[i].shape, sel, orig);
            MSHookMessageEx(cls, sel, imp_implementationWithBlock(block), orig);
            hooked++;
        }
    }
    SPKLog(@"MobileConfig", @"Wrapped %lu MobileConfig getters", (unsigned long)hooked);
}

static void SPKMCRegister(SPKMCOverride entry) {
    if (!entry.param || !entry.prefKey)
        return;
    // Registration runs from the startup installers on the main thread; the
    // lock only guards against a stray background caller.
    static NSLock *lock;
    static dispatch_once_t lockOnce;
    dispatch_once(&lockOnce, ^{
        lock = [[NSLock alloc] init];
    });
    [lock lock];
    size_t count = atomic_load_explicit(&sSPKMCOverrideCount, memory_order_relaxed);
    if (count >= SPK_MC_MAX_OVERRIDES) {
        [lock unlock];
        SPKLog(@"MobileConfig", @"Override table full; 0x%016llx not registered", entry.param);
        return;
    }
    // The registry holds the key without retaining it; keep it alive for the process.
    entry.prefKey = (__bridge NSString *)CFBridgingRetain([entry.prefKey copy]);
    if (entry.mode)
        entry.mode = (__bridge NSString *)CFBridgingRetain([entry.mode copy]);
    sSPKMCOverrides[count] = entry;
    atomic_store_explicit(&sSPKMCOverrideCount, count + 1, memory_order_release);
    atomic_fetch_or_explicit(SPKMCFilterWord(entry.param), SPKMCFilterBit(entry.param), memory_order_release);
    [lock unlock];

    static dispatch_once_t hooksOnce;
    dispatch_once(&hooksOnce, ^{
        SPKMCInstallReadHooks(NO);
    });
    if (entry.type == SPKMobileConfigParamTypeInt) {
        static dispatch_once_t intHooksOnce;
        dispatch_once(&intHooksOnce, ^{
            SPKMCInstallReadHooks(YES);
        });
    }
}

void SPKMobileConfigOverrideBool(unsigned long long param, NSString *prefKey, BOOL value) {
    SPKMCRegister((SPKMCOverride){.param = param, .prefKey = prefKey, .type = SPKMobileConfigParamTypeBool, .boolValue = value});
}

void SPKMobileConfigOverrideInt(unsigned long long param, NSString *prefKey, long long value) {
    SPKMCRegister((SPKMCOverride){.param = param, .prefKey = prefKey, .type = SPKMobileConfigParamTypeInt, .intValue = value});
}

void SPKMobileConfigOverrideDouble(unsigned long long param, NSString *prefKey, double value) {
    SPKMCRegister((SPKMCOverride){.param = param, .prefKey = prefKey, .type = SPKMobileConfigParamTypeDouble, .doubleValue = value});
}

void SPKMobileConfigOverrideBoolForMode(unsigned long long param, NSString *prefKey, NSString *mode, BOOL value) {
    if (!mode)
        return;
    SPKMCRegister((SPKMCOverride){.param = param, .prefKey = prefKey, .mode = mode, .type = SPKMobileConfigParamTypeBool, .boolValue = value});
}
