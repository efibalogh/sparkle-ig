#import <Foundation/Foundation.h>

// Whether this Instagram build ships the "Just watched" button's config.
FOUNDATION_EXPORT BOOL SPKProfileJustWatchedButtonIsAvailable(void);

// Whether Instagram's server was last seen giving the current account the button
// on its own. Only known once a profile was opened from a reel.
FOUNDATION_EXPORT BOOL SPKProfileJustWatchedButtonIsProvidedByInstagram(void);
