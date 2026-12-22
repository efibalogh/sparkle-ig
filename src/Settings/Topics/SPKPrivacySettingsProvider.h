#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@class SPKSetting;

/// Data Privacy page: one switch per telemetry category. Every switch defaults
/// to on and is read at call time by the blockers, so changes apply without a
/// restart.
@interface SPKPrivacySettingsProvider : NSObject
+ (SPKSetting *)rootSetting;
@end

NS_ASSUME_NONNULL_END
