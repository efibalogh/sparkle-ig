#import <UIKit/UIKit.h>

// What a tap on the Explore tab does while Explore is already showing
// (explore_tab_tap_action). Read by the tab button hook, which opens search,
// and by Explore's own tab-tap handler, which scrolls and refreshes.
static NSString *const SPKExploreTabTapActionKey = @"explore_tab_tap_action";
static NSString *const SPKExploreTabTapActionDefault = @"default";
static NSString *const SPKExploreTabTapActionScrollToTop = @"scroll_top";
static NSString *const SPKExploreTabTapActionSearch = @"search";
static NSString *const SPKExploreTabTapActionScrollThenSearch = @"scroll_then_search";

typedef NS_ENUM(NSInteger, SPKExploreTabTapAction) {
    SPKExploreTabTapActionKindDefault = 0,
    SPKExploreTabTapActionKindScrollToTop,
    SPKExploreTabTapActionKindSearch,
    SPKExploreTabTapActionKindScrollThenSearch,
};

FOUNDATION_EXPORT SPKExploreTabTapAction SPKExploreCurrentTabTapAction(void);
// Whether Explore's grid sits at its top. YES when no grid can be found.
FOUNDATION_EXPORT BOOL SPKExploreGridIsAtTop(UIViewController *explore);
// Skips Explore's own handling of the tap being pressed, because search opens.
FOUNDATION_EXPORT void SPKExploreSkipNextTabTapAction(void);
