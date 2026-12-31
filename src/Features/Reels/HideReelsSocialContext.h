#import <Foundation/Foundation.h>

// Posted when the Hide Social Context preference changes from the settings UI. Reels that are
// already built do not lay their caption area out again on their own, so the change would
// otherwise only reach them after they are scrolled away and reconfigured.
FOUNDATION_EXPORT NSNotificationName const SPKHideReelsSocialContextDidChangeNotification;
