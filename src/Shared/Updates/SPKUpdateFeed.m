//  SPKUpdateFeed.m

#import "SPKUpdateFeed.h"
#import <Security/Security.h>

NSErrorDomain const SPKUpdateFeedErrorDomain = @"SPKUpdateFeedErrorDomain";
NSErrorUserInfoKey const SPKUpdateFeedRequiredOSVersionKey = @"SPKUpdateFeedRequiredOSVersion";

// The release key's public half: a P-256 point in X9.63 uncompressed form (0x04 || X || Y), as
// `tools/release_ipa.py pubkey` prints it. The private half never leaves the release machine.
static NSString *const kSPKReleaseKeyBase64 = @"BLZS/DIhWa/vR+Bu7U79Het/DUDn4QFX/vMGP++2VFnDCeBn0BjCwBS3OqYn8qK3Z84fUJoLZiZR1/wKqy2dkh0=";
// The first 8 bytes of the key's SHA-256, in hex. A feed names the key it was signed with, so a
// future key can be added beside this one without breaking older builds' error messages.
static NSString *const kSPKReleaseKeyID = @"e9dd88cf14d0dc0f";
static const NSInteger kSPKFeedSchema = 1;

static NSString *const kSPKVariantStandard = @"standard";
static NSString *const kSPKVariantNoExtensions = @"no-ext";

static NSError *SPKUpdateFeedMakeError(SPKUpdateFeedError code, NSString *reason) {
    // Diagnostic only: shown in logs and dev builds, never as user-facing copy.
    return [NSError errorWithDomain:SPKUpdateFeedErrorDomain code:code userInfo:@{NSDebugDescriptionErrorKey : reason}];
}

static NSString *SPKStringValue(NSDictionary *dictionary, NSString *key) {
    id value = dictionary[key];
    return [value isKindOfClass:[NSString class]] && [value length] ? value : nil;
}

/// Lowercase or uppercase hex of exactly `length` bytes, or nil.
static NSData *SPKDataFromHex(NSString *hex, NSUInteger length) {
    if (hex.length != length * 2)
        return nil;
    NSMutableData *data = [NSMutableData dataWithLength:length];
    uint8_t *bytes = data.mutableBytes;
    for (NSUInteger i = 0; i < length; i++) {
        unsigned int value = 0;
        for (NSUInteger j = 0; j < 2; j++) {
            unichar c = [hex characterAtIndex:i * 2 + j];
            unsigned int nibble;
            if (c >= '0' && c <= '9')
                nibble = c - '0';
            else if (c >= 'a' && c <= 'f')
                nibble = c - 'a' + 10;
            else if (c >= 'A' && c <= 'F')
                nibble = c - 'A' + 10;
            else
                return nil;
            value = (value << 4) | nibble;
        }
        bytes[i] = (uint8_t)value;
    }
    return data;
}

/// Digits separated by single dots, as the release tooling writes versions.
static BOOL SPKIsPlainVersion(NSString *version) {
    if (!version.length)
        return NO;
    NSArray<NSString *> *parts = [version componentsSeparatedByString:@"."];
    NSCharacterSet *nonDigits = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
    for (NSString *part in parts) {
        if (!part.length || [part rangeOfCharacterFromSet:nonDigits].location != NSNotFound)
            return NO;
    }
    return YES;
}

@interface SPKUpdateBuild ()
@property (nonatomic, copy, readwrite) NSString *variant;
@property (nonatomic, copy, readwrite) NSString *instagramVersion;
@property (nonatomic, copy, readwrite) NSString *fileName;
@property (nonatomic, copy, readwrite) NSURL *URL;
@property (nonatomic, readwrite) unsigned long long size;
@property (nonatomic, copy, readwrite) NSData *sha256;
@property (nonatomic, copy, readwrite, nullable) NSString *minimumOSVersion;
@end

@implementation SPKUpdateBuild

/// Nil for an entry this build cannot use. A variant it does not know is skipped rather than
/// failing the feed, so a later release can add one.
+ (nullable instancetype)buildFromDictionary:(id)entry {
    if (![entry isKindOfClass:[NSDictionary class]])
        return nil;
    NSString *variant = SPKStringValue(entry, @"variant");
    if (![variant isEqualToString:kSPKVariantStandard] && ![variant isEqualToString:kSPKVariantNoExtensions])
        return nil;
    NSString *name = SPKStringValue(entry, @"name");
    NSString *urlString = SPKStringValue(entry, @"url");
    NSURL *url = urlString ? [NSURL URLWithString:urlString] : nil;
    id size = entry[@"size"];
    NSData *sha256 = SPKDataFromHex(SPKStringValue(entry, @"sha256"), 32);
    if (!name || [name containsString:@"/"] || ![name.lowercaseString hasSuffix:@".ipa"])
        return nil;
    if (![url.scheme.lowercaseString isEqualToString:@"https"] || !url.host.length)
        return nil;
    // NSJSONSerialization gives integers as NSNumber; a fraction, a negative or a bool is not a size.
    if (![size isKindOfClass:[NSNumber class]] || strcmp([size objCType], @encode(char)) == 0 || [size doubleValue] < 1 ||
        [size doubleValue] != floor([size doubleValue]))
        return nil;
    if (!sha256)
        return nil;
    // Optional, but a value that is present must be a version, or the build is unusable.
    id minimumOS = entry[@"min_ios"];
    if (minimumOS && !([minimumOS isKindOfClass:[NSString class]] && SPKIsPlainVersion(minimumOS)))
        return nil;

    SPKUpdateBuild *build = [SPKUpdateBuild new];
    build.variant = variant;
    build.instagramVersion = SPKStringValue(entry, @"instagram") ?: @"";
    build.fileName = name;
    build.URL = url;
    build.size = [size unsignedLongLongValue];
    build.sha256 = sha256;
    build.minimumOSVersion = minimumOS;
    return build;
}

- (BOOL)runsOnThisDevice {
    if (!self.minimumOSVersion)
        return YES;
    NSArray<NSString *> *parts = [self.minimumOSVersion componentsSeparatedByString:@"."];
    NSOperatingSystemVersion required = {
        parts[0].integerValue,
        parts.count > 1 ? parts[1].integerValue : 0,
        parts.count > 2 ? parts[2].integerValue : 0,
    };
    return [NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:required];
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@ %@ IG %@ iOS %@+ %llu bytes %@>", self.class, self.variant, self.instagramVersion, self.minimumOSVersion ?: @"?",
                                      self.size, self.URL.absoluteString];
}

@end

@interface SPKUpdateRelease ()
@property (nonatomic, copy, readwrite) NSString *version;
@property (nonatomic, copy, readwrite, nullable) NSString *date;
@property (nonatomic, copy, readwrite) NSArray<SPKUpdateBuild *> *builds;
@end

@implementation SPKUpdateRelease

- (nullable SPKUpdateBuild *)buildForCurrentInstallWithError:(NSError **)error {
    NSString *variant = [SPKUpdateFeed currentInstallVariant];
    SPKUpdateBuild *tooNew = nil;
    for (SPKUpdateBuild *build in self.builds) {
        if (![build.variant isEqualToString:variant])
            continue;
        if (build.runsOnThisDevice)
            return build;
        tooNew = build;
    }
    if (error && tooNew) {
        NSString *reason = [NSString stringWithFormat:@"%@ %@ needs iOS %@", self.version, variant, tooNew.minimumOSVersion];
        *error = [NSError errorWithDomain:SPKUpdateFeedErrorDomain
                                     code:SPKUpdateFeedErrorIncompatibleOS
                                 userInfo:@{NSDebugDescriptionErrorKey : reason, SPKUpdateFeedRequiredOSVersionKey : tooNew.minimumOSVersion}];
    } else if (error) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorNoMatchingBuild, [NSString stringWithFormat:@"no %@ build in %@", variant, self.version]);
    }
    return nil;
}

@end

@implementation SPKUpdateFeed

+ (nullable SecKeyRef)copyReleaseKey CF_RETURNS_RETAINED {
    NSData *raw = [[NSData alloc] initWithBase64EncodedString:kSPKReleaseKeyBase64 options:0];
    if (raw.length != 65)
        return NULL;
    NSDictionary *attributes = @{
        (__bridge id)kSecAttrKeyType : (__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
        (__bridge id)kSecAttrKeyClass : (__bridge id)kSecAttrKeyClassPublic,
        (__bridge id)kSecAttrKeySizeInBits : @256,
    };
    return SecKeyCreateWithData((__bridge CFDataRef)raw, (__bridge CFDictionaryRef)attributes, NULL);
}

+ (BOOL)verifySignature:(NSData *)signature ofMessage:(NSData *)message {
    SecKeyRef key = [self copyReleaseKey];
    if (!key)
        return NO;
    SecKeyAlgorithm algorithm = kSecKeyAlgorithmECDSASignatureMessageX962SHA256;
    BOOL ok = SecKeyIsAlgorithmSupported(key, kSecKeyOperationTypeVerify, algorithm) &&
              SecKeyVerifySignature(key, algorithm, (__bridge CFDataRef)message, (__bridge CFDataRef)signature, NULL);
    CFRelease(key);
    return ok;
}

+ (nullable SPKUpdateRelease *)releaseFromSignedFeedData:(NSData *)data error:(NSError **)error {
    NSError *failure = nil;
    SPKUpdateRelease *release = [self parseSignedFeedData:data error:&failure];
    if (!release && error)
        *error = failure;
    return release;
}

+ (nullable SPKUpdateRelease *)parseSignedFeedData:(NSData *)data error:(NSError **)error {
    id envelope = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    if (![envelope isKindOfClass:[NSDictionary class]]) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorMalformed, @"envelope is not a JSON object");
        return nil;
    }
    if (![SPKStringValue(envelope, @"alg") isEqualToString:@"ES256"]) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorMalformed, @"alg is not ES256");
        return nil;
    }
    NSString *keyID = SPKStringValue(envelope, @"key_id");
    if (![keyID isEqualToString:kSPKReleaseKeyID]) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorUnknownKey, [NSString stringWithFormat:@"key_id %@", keyID ?: @"missing"]);
        return nil;
    }
    NSString *payloadText = SPKStringValue(envelope, @"payload");
    NSString *signatureText = SPKStringValue(envelope, @"signature");
    NSData *payload = payloadText ? [[NSData alloc] initWithBase64EncodedString:payloadText options:0] : nil;
    NSData *signature = signatureText ? [[NSData alloc] initWithBase64EncodedString:signatureText options:0] : nil;
    if (!payload.length || !signature.length) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorMalformed, @"payload or signature is not base64");
        return nil;
    }
    if (![self verifySignature:signature ofMessage:payload]) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorBadSignature, @"signature does not verify");
        return nil;
    }

    // Signed by the release key from here on: what follows guards against tooling bugs and future
    // formats, not against a forger.
    id root = [NSJSONSerialization JSONObjectWithData:payload options:0 error:NULL];
    if (![root isKindOfClass:[NSDictionary class]]) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorMalformed, @"payload is not a JSON object");
        return nil;
    }
    id schema = root[@"schema"];
    if (![schema isKindOfClass:[NSNumber class]] || [schema integerValue] != kSPKFeedSchema) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorUnsupportedSchema, [NSString stringWithFormat:@"schema %@", schema ?: @"missing"]);
        return nil;
    }
    NSString *version = SPKStringValue(root, @"version");
    if (!SPKIsPlainVersion(version)) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorMalformed, @"version is missing or not dotted digits");
        return nil;
    }
    id entries = root[@"builds"];
    NSMutableArray<SPKUpdateBuild *> *builds = [NSMutableArray array];
    if ([entries isKindOfClass:[NSArray class]]) {
        for (id entry in entries) {
            SPKUpdateBuild *build = [SPKUpdateBuild buildFromDictionary:entry];
            if (build)
                [builds addObject:build];
        }
    }
    if (builds.count == 0) {
        *error = SPKUpdateFeedMakeError(SPKUpdateFeedErrorNoMatchingBuild, @"no usable builds");
        return nil;
    }

    SPKUpdateRelease *release = [SPKUpdateRelease new];
    release.version = version;
    release.date = SPKStringValue(root, @"date");
    release.builds = builds;
    return release;
}

+ (NSString *)currentInstallVariant {
    // The no-ext IPA ships without any app extension; the standard one always carries at least
    // the Safari extension, so any extension at all means the standard build.
    static NSString *variant;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        variant = kSPKVariantNoExtensions;
        NSURL *plugIns = NSBundle.mainBundle.builtInPlugInsURL;
        NSArray<NSURL *> *contents = plugIns ? [NSFileManager.defaultManager contentsOfDirectoryAtURL:plugIns includingPropertiesForKeys:nil options:0 error:NULL] : nil;
        for (NSURL *item in contents) {
            if ([item.pathExtension.lowercaseString isEqualToString:@"appex"]) {
                variant = kSPKVariantStandard;
                break;
            }
        }
    });
    return variant;
}

@end
