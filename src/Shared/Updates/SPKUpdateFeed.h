//  SPKUpdateFeed.h
//  Reads and verifies the signed release feed that lists a version's sideload IPAs.
//
//  `latest.json` only announces a version. Where its builds can be downloaded, how large they are
//  and what they hash to comes from a separate feed, `feed/<version>.json`, signed by the release
//  key whose public half is built into Sparkle. The feed is an envelope:
//
//      {"alg": "ES256", "key_id": "<16 hex>", "payload": "<base64>", "signature": "<base64 DER>"}
//
//  The signature covers the payload's decoded bytes exactly as published, so nothing here has to
//  re-serialize JSON to check it. Only after it verifies is the payload parsed:
//
//      {"schema": 1, "version": "1.7.0", "date": "2026-11-28",
//       "builds": [{"variant": "standard" | "no-ext", "instagram": "457.0.0", "name": "…ipa",
//                   "url": "https://…", "size": 397780988, "sha256": "<64 hex>",
//                   "min_ios": "16.3"}]}
//
//  `min_ios` is optional: feeds published before it existed omit it.
//
//  This file depends on Foundation and Security only.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const SPKUpdateFeedErrorDomain;
/// On an IncompatibleOS error: the iOS version the build needs, such as "16.3".
FOUNDATION_EXPORT NSErrorUserInfoKey const SPKUpdateFeedRequiredOSVersionKey;

typedef NS_ERROR_ENUM(SPKUpdateFeedErrorDomain, SPKUpdateFeedError){
    SPKUpdateFeedErrorNoFeed = 1,        // the announced release names no feed
    SPKUpdateFeedErrorNetwork,           // the feed could not be fetched
    SPKUpdateFeedErrorMalformed,         // not an envelope, or a payload that does not parse
    SPKUpdateFeedErrorUnknownKey,        // signed by a key this build does not trust
    SPKUpdateFeedErrorBadSignature,      // the signature does not match the payload
    SPKUpdateFeedErrorUnsupportedSchema, // a newer feed format than this build reads
    SPKUpdateFeedErrorVersionMismatch,   // the signed version is not the announced one, or not newer
    SPKUpdateFeedErrorNoMatchingBuild,   // no build for this install's variant
    SPKUpdateFeedErrorIncompatibleOS,    // the build for this variant needs a newer iOS
};

/// One IPA of a release.
@interface SPKUpdateBuild : NSObject
/// "standard" (keeps the app extensions) or "no-ext".
@property (nonatomic, copy, readonly) NSString *variant;
@property (nonatomic, copy, readonly) NSString *instagramVersion;
@property (nonatomic, copy, readonly) NSString *fileName;
/// Always https.
@property (nonatomic, copy, readonly) NSURL *URL;
@property (nonatomic, readonly) unsigned long long size;
/// 32 bytes.
@property (nonatomic, copy, readonly) NSData *sha256;
/// The app's MinimumOSVersion, or nil when the feed predates the field.
@property (nonatomic, copy, readonly, nullable) NSString *minimumOSVersion;
/// NO when this device's iOS is older than `minimumOSVersion`.
@property (nonatomic, readonly) BOOL runsOnThisDevice;
@end

/// A verified feed payload.
@interface SPKUpdateRelease : NSObject
/// Normalized, without a leading "v".
@property (nonatomic, copy, readonly) NSString *version;
@property (nonatomic, copy, readonly, nullable) NSString *date;
@property (nonatomic, copy, readonly) NSArray<SPKUpdateBuild *> *builds;

/// The build matching how this copy of the app was built: the no-ext IPA when the app carries no
/// app extensions, the standard one otherwise. Fails with NoMatchingBuild when the release has no
/// such build, and IncompatibleOS when it needs a newer iOS than this device runs.
- (nullable SPKUpdateBuild *)buildForCurrentInstallWithError:(NSError **)error;
@end

@interface SPKUpdateFeed : NSObject

/// Verifies a feed envelope against the built-in release key and parses its payload. Fails on
/// anything unsigned, signed by another key, or in a schema this build does not know. Version
/// policy (announced version, newer than installed) is the caller's.
+ (nullable SPKUpdateRelease *)releaseFromSignedFeedData:(NSData *)data error:(NSError **)error;

/// "standard" when the running app bundle contains app extensions, "no-ext" otherwise.
+ (NSString *)currentInstallVariant;

@end

NS_ASSUME_NONNULL_END
