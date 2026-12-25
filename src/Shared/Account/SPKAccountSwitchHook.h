#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// Switches Instagram to another signed-in account, the way a tapped push for that
/// account does. Returns NO when Instagram refuses, for example during an upload.
///
/// The switch finishes later: wait for `+[SPKUtils currentUserPK]` to become `pk`.
BOOL SPKAccountSwitchToPK(NSString *pk);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
