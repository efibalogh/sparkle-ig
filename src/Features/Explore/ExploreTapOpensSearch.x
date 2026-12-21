#import "../../InstagramHeaders.h"
#import "../../Shared/Navigation/SPKTabConfiguration.h"
#import "../../Utils.h"
#import "SPKExploreTabTap.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>

// ---------------------------------------------------------------------------
// Open search from the Explore tab.
//
// A tap on the Explore tab opens search straight away. Coming from another tab
// that is Open Search From Other Tabs; while Explore is showing it is Tap While
// on Explore's Open Search, or Scroll, Then Search once the grid is at the
// top (further down, the tap only scrolls up, see ExploreRefreshControls.x).
// Search is opened through Explore's own
// -showSearchControllerAnimated: (410 and 459), so Instagram picks whichever
// search screen this install uses.
//
// Only real taps count. Sparkle applies the launch tab by pressing the tab
// button, and that press is let through. A Saved tab drawn in the Search slot
// keeps its own behaviour. A screen pushed on Explore (a post, a profile) is
// left alone: the tap pops back to Explore as usual and search is not stacked
// over it.
//
// Instagram's search opens with the keyboard up. With Show Keyboard off, the
// search bar is refused first responder for a moment while Sparkle opens
// search, so the keyboard never comes up. Should that miss, the keyboard is put
// away once search has settled.
// ---------------------------------------------------------------------------

static NSString *const kSPKExploreSearchFromOtherTabsKey = @"explore_tab_search_from_other_tabs";
static NSString *const kSPKExploreTapSearchKeyboardKey = @"explore_tap_search_keyboard";

// Implemented in Navigation.xm.
BOOL SPKNavigationIsApplyingLaunchTab(void);

// While set, Explore's search bar refuses to become first responder.
static CFTimeInterval sSPKExploreBlockSearchFocusUntil = 0;

// Explore without instantiating it. 410 has no IfInstantiated getter; there the
// selected tab's stack is checked instead, which only finds Explore once it has
// been shown, and that is the only case where its state matters.
static IGExploreViewController *SPKExploreLoadedController(IGTabBarController *controller) {
    id explore = nil;
    if ([controller respondsToSelector:@selector(exploreViewControllerIfInstantiated)]) {
        explore = [controller exploreViewControllerIfInstantiated];
    } else {
        UIViewController *selected = controller.selectedViewController;
        if ([selected isKindOfClass:[UINavigationController class]])
            explore = ((UINavigationController *)selected).viewControllers.firstObject;
    }
    Class exploreClass = %c(IGExploreViewController);
    return (exploreClass && [explore isKindOfClass:exploreClass]) ? explore : nil;
}

static BOOL SPKExploreRootIsOnTop(IGExploreViewController *explore) {
    UINavigationController *navigation = explore.navigationController;
    return !navigation || navigation.viewControllers.count <= 1;
}

static BOOL SPKExploreSearchIsShowing(IGExploreViewController *explore) {
    return [explore respondsToSelector:@selector(isSearchShowing)] && [explore isSearchShowing];
}

static UITextField *SPKExploreSearchField(IGExploreViewController *explore) {
    UIView *root = explore.navigationController.view ?: explore.viewIfLoaded;
    if (!root)
        return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    UITextField *firstVisible = nil;
    NSUInteger scanned = 0;
    while (queue.count > 0 && scanned < 600) {
        UIView *view = queue.firstObject;
        [queue removeObjectAtIndex:0];
        scanned++;
        if (view.hidden || view.alpha < 0.01)
            continue;
        if ([view isKindOfClass:[UITextField class]] && view.window) {
            if (view.isFirstResponder)
                return (UITextField *)view;
            if (!firstVisible)
                firstVisible = (UITextField *)view;
            continue;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    return firstVisible;
}

// Once search has settled, the keyboard is checked against the setting: brought
// up if Instagram left it down, put away if the focus block missed.
static void SPKExploreApplySearchKeyboard(IGExploreViewController *explore, BOOL wantsKeyboard) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        sSPKExploreBlockSearchFocusUntil = 0;
        if (!SPKExploreSearchIsShowing(explore))
            return;
        UITextField *field = SPKExploreSearchField(explore);
        if (!field) {
            SPKLog(@"Explore", @"[Sparkle] Explore tap search: no search field found");
            return;
        }
        if (wantsKeyboard && !field.isFirstResponder) {
            [field becomeFirstResponder];
            SPKLog(@"Explore", @"[Sparkle] Explore tap search: raised the keyboard (%@)", NSStringFromClass(field.class));
        } else if (!wantsKeyboard && field.isFirstResponder) {
            [field resignFirstResponder];
            SPKLog(@"Explore", @"[Sparkle] Explore tap search: focus block missed, put the keyboard away (%@)", NSStringFromClass(field.class));
        }
    });
}

// The first tap can arrive before Explore has been built or put on screen, and
// search only opens from a visible Explore, so it waits a few turns for that.
static void SPKExploreOpenSearch(IGTabBarController *controller, NSUInteger attempt) {
    IGExploreViewController *explore = nil;
    if ([controller respondsToSelector:@selector(exploreViewController)])
        explore = [controller exploreViewController];
    Class exploreClass = %c(IGExploreViewController);
    if (!exploreClass || ![explore isKindOfClass:exploreClass] ||
        ![explore respondsToSelector:@selector(showSearchControllerAnimated:)]) {
        SPKLog(@"Explore", @"[Sparkle] Explore tap search: no Explore screen (%@)", explore ? NSStringFromClass([explore class]) : @"nil");
        return;
    }
    if ([controller respondsToSelector:@selector(isOnExplore)] && ![controller isOnExplore])
        return;

    if (!explore.viewIfLoaded.window) {
        if (attempt >= 10) {
            SPKLog(@"Explore", @"[Sparkle] Explore tap search: Explore never appeared");
            return;
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SPKExploreOpenSearch(controller, attempt + 1);
        });
        return;
    }
    if (!SPKExploreRootIsOnTop(explore) || SPKExploreSearchIsShowing(explore))
        return;

    BOOL wantsKeyboard = [SPKUtils getBoolPref:kSPKExploreTapSearchKeyboardKey];
    sSPKExploreBlockSearchFocusUntil = wantsKeyboard ? 0 : CACurrentMediaTime() + 1.0;
    [explore showSearchControllerAnimated:YES];
    SPKLog(@"Explore", @"[Sparkle] Explore tap search: opened search (attempt %lu, showing=%d, keyboard=%d)",
           (unsigned long)attempt, SPKExploreSearchIsShowing(explore), wantsKeyboard);
    SPKExploreApplySearchKeyboard(explore, wantsKeyboard);
}

%group SPKExploreTapOpensSearchHooks

%hook IGTabBarController

- (void)_exploreButtonPressed {
    SPKExploreTabTapAction action = SPKExploreCurrentTabTapAction();
    BOOL tapSearches = action == SPKExploreTabTapActionKindSearch || action == SPKExploreTabTapActionKindScrollThenSearch;
    BOOL fromOtherTabs = [SPKUtils getBoolPref:kSPKExploreSearchFromOtherTabsKey];
    if ((!tapSearches && !fromOtherTabs) || SPKNavigationIsApplyingLaunchTab() ||
        [SPKEffectiveSavedCarrier() isEqualToString:SPKTabIdentifierSearch]) {
        %orig;
        return;
    }

    // Read before the press: it pops a pushed screen and switches tabs.
    BOOL wasOnExplore = [self respondsToSelector:@selector(isOnExplore)] && [self isOnExplore];
    IGExploreViewController *explore = SPKExploreLoadedController(self);
    BOOL rootOnTop = !explore || SPKExploreRootIsOnTop(explore);
    BOOL searchShowing = explore && SPKExploreSearchIsShowing(explore);
    BOOL opensSearch = NO;
    if (rootOnTop && !searchShowing) {
        if (!wasOnExplore)
            opensSearch = fromOtherTabs;
        else if (action == SPKExploreTabTapActionKindSearch)
            opensSearch = YES;
        else if (action == SPKExploreTabTapActionKindScrollThenSearch)
            opensSearch = !explore || SPKExploreGridIsAtTop(explore);
    }

    SPKLog(@"Explore", @"[Sparkle] Explore tap: action=%ld fromOtherTabs=%d onExplore=%d rootOnTop=%d searchShowing=%d -> open=%d",
           (long)action, fromOtherTabs, wasOnExplore, rootOnTop, searchShowing, opensSearch);

    // Instagram's own action for a tap on Explore (scroll up, maybe reload)
    // would only run behind search.
    if (opensSearch && wasOnExplore)
        SPKExploreSkipNextTabTapAction();
    %orig;

    if (!opensSearch)
        return;
    __weak IGTabBarController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        IGTabBarController *controller = weakSelf;
        if (controller)
            SPKExploreOpenSearch(controller, 0);
    });
}

%end

%hook IGSearchBar

- (BOOL)becomeFirstResponder {
    if (CACurrentMediaTime() < sSPKExploreBlockSearchFocusUntil) {
        SPKLog(@"Explore", @"[Sparkle] Explore tap search: kept the keyboard down");
        return NO;
    }
    return %orig;
}

%end

%end

// Installed regardless of the settings: both are read on every tap.
void SPKInstallExploreTapOpensSearchHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKExploreTapOpensSearchHooks);
    });
}
