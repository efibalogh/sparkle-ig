#import "../../InstagramHeaders.h"
#import "../../Shared/i18n/SPKStrings.h"
#import "../../Utils.h"
#import "SPKExploreTabTap.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

// ---------------------------------------------------------------------------
// Explore refresh controls.
//
// Tap While on Explore: Instagram's tab-tap handler (-scrollToTopOnTappedTabBar)
// scrolls the grid up and reloads it. Every choice but Default only
// scrolls up here: Scroll to Top never reloads, and the two search choices get
// here only when the tap is not opening search (Scroll, Then Search away
// from the top). Opening search itself is ExploreTapOpensSearch.x.
//
// Confirm Explore Refresh: asks before the grid reloads from a pull or a tab
// tap. A pull reaches the grid's -_handleRefreshControlTriggered:, and a
// cancelled pull only has the control's own loading state to end, since the
// grid never heard of it. A tab tap reloads without the refresh control, so
// -scrollToTopOnTappedTabBar is gated on its own: the tap scrolls the grid up,
// starts the spinner and asks, as a pull would.
//
// Only the main Explore grid is gated: the same grid controller also backs
// other screens, so it must sit under IGExploreViewController.
// ---------------------------------------------------------------------------

static NSString *const kSPKExploreConfirmRefreshKey = @"explore_confirm_refresh";

static BOOL sSPKExploreRunningConfirmedRefresh = NO;
static BOOL sSPKExplorePromptPending = NO;
// Set when Open Search on Tap handles a tap on Explore: Instagram's own tab-tap
// action would only reload the grid behind search.
static CFTimeInterval sSPKExploreSkipTabTapUntil = 0;

void SPKExploreSkipNextTabTapAction(void) {
    sSPKExploreSkipTabTapUntil = CACurrentMediaTime() + 0.5;
}

SPKExploreTabTapAction SPKExploreCurrentTabTapAction(void) {
    NSString *action = [SPKUtils getStringPref:SPKExploreTabTapActionKey];
    if ([action isEqualToString:SPKExploreTabTapActionScrollToTop])
        return SPKExploreTabTapActionKindScrollToTop;
    if ([action isEqualToString:SPKExploreTabTapActionSearch])
        return SPKExploreTabTapActionKindSearch;
    if ([action isEqualToString:SPKExploreTabTapActionScrollThenSearch])
        return SPKExploreTabTapActionKindScrollThenSearch;
    return SPKExploreTabTapActionKindDefault;
}

static BOOL SPKExploreIsMainGrid(UIViewController *grid) {
    Class exploreClass = %c(IGExploreViewController);
    UIViewController *parent = grid.parentViewController;
    for (NSUInteger depth = 0; parent && exploreClass && depth < 4; depth++) {
        if ([parent isKindOfClass:exploreClass])
            return YES;
        parent = parent.parentViewController;
    }
    return NO;
}

static IGRefreshControl *SPKExploreGridRefreshControl(id grid, id sender) {
    Class controlClass = objc_getClass("IGRefreshControl");
    if (controlClass && [sender isKindOfClass:controlClass])
        return sender;
    id control = [SPKUtils getIvarForObj:grid name:"_refreshControl"];
    return (controlClass && [control isKindOfClass:controlClass]) ? control : nil;
}

static void SPKExploreLogRefreshCaller(NSString *entry) {
#if SPK_DEV
    NSArray<NSString *> *stack = [NSThread callStackSymbols];
    NSRange range = NSMakeRange(1, MIN((NSUInteger)8, stack.count > 1 ? stack.count - 1 : 0));
    SPKLog(@"Explore", @"[Sparkle] Explore refresh probe: %@ from\n%@", entry, [[stack subarrayWithRange:range] componentsJoinedByString:@"\n"]);
#else
    SPKLog(@"Explore", @"[Sparkle] Explore refresh: %@", entry);
#endif
}

static BOOL SPKExploreScrollViewIsAtTop(UIScrollView *scrollView) {
    return scrollView.contentOffset.y <= -scrollView.adjustedContentInset.top + 1.0;
}

// The grid's scroll view is the one its refresh control is attached to.
static UIScrollView *SPKExploreGridScrollView(id grid) {
    IGRefreshControl *control = SPKExploreGridRefreshControl(grid, nil);
    id scrollView = control ? [SPKUtils getIvarForObj:control name:"_scrollView"] : nil;
    if ([scrollView isKindOfClass:[UIScrollView class]])
        return scrollView;
    if ([grid respondsToSelector:@selector(collectionView)]) {
        id collectionView = ((id (*)(id, SEL))objc_msgSend)(grid, @selector(collectionView));
        if ([collectionView isKindOfClass:[UIScrollView class]])
            return collectionView;
    }
    return nil;
}

BOOL SPKExploreGridIsAtTop(UIViewController *explore) {
    id grid = explore ? [SPKUtils getIvarForObj:explore name:"_gridViewController"] : nil;
    UIScrollView *scrollView = grid ? SPKExploreGridScrollView(grid) : nil;
    return !scrollView || SPKExploreScrollViewIsAtTop(scrollView);
}

static void SPKExploreScrollGridToTop(id explore, NSString *reason) {
    id grid = [SPKUtils getIvarForObj:explore name:"_gridViewController"];
    if ([grid respondsToSelector:@selector(scrollToTopAnimated:)]) {
        [(IGExploreGridViewController *)grid scrollToTopAnimated:YES];
        SPKLog(@"Explore", @"[Sparkle] Explore tab tap: %@", reason);
    } else {
        SPKLog(@"Explore", @"[Sparkle] Explore tab tap: no grid (%@), tap ignored", grid ? NSStringFromClass([grid class]) : @"nil");
    }
}

// Bumped by every tab-tap prompt so a late spinner start belonging to an
// answered prompt does nothing.
static NSUInteger sSPKExploreTapPromptToken = 0;
static BOOL sSPKExploreTapSpinnerStarted = NO;

// Starting the spinner mid-scroll lets the scroll events tear it down again, so
// it waits for the grid to arrive at the top (or gives up waiting after a while
// and starts anyway). The ValueChanged it sends reaches the grid's refresh
// handler while the prompt is pending, which drops it.
static void SPKExploreStartTapSpinnerWhenAtTop(id grid, NSUInteger token, NSInteger attemptsLeft) {
    if (token != sSPKExploreTapPromptToken || !sSPKExplorePromptPending || !grid)
        return;
    IGRefreshControl *control = SPKExploreGridRefreshControl(grid, nil);
    UIScrollView *scrollView = SPKExploreGridScrollView(grid);
    BOOL settled = !scrollView || (SPKExploreScrollViewIsAtTop(scrollView) && !scrollView.isDecelerating);
    if (!settled && attemptsLeft > 0) {
        __weak id weakGrid = grid;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SPKExploreStartTapSpinnerWhenAtTop(weakGrid, token, attemptsLeft - 1);
        });
        return;
    }
    if (!control || control.refreshState != 0 || ![control respondsToSelector:@selector(startLoadingAnimated:)])
        return;
    sSPKExploreTapSpinnerStarted = YES;
    [control startLoadingAnimated:YES];
}

// The tap scrolls the grid up and starts the refresh control's spinner as for a
// pull, with the prompt already up. Confirming runs the grid's pull refresh,
// which ends the spinner when the new grid arrives; cancelling ends it.
static void SPKExploreConfirmTabRefresh(UIViewController *explore) {
    id grid = [SPKUtils getIvarForObj:explore name:"_gridViewController"];
    if (![grid respondsToSelector:@selector(_handleRefreshControlTriggered:)]) {
        SPKExploreScrollGridToTop(explore, @"no refresh handler, scrolled to the top");
        return;
    }
    sSPKExplorePromptPending = YES;
    sSPKExploreTapSpinnerStarted = NO;
    NSUInteger token = ++sSPKExploreTapPromptToken;
    __weak id weakGrid = grid;
    [SPKUtils showConfirmation:^{
        sSPKExplorePromptPending = NO;
        sSPKExploreTapPromptToken++;
        id strongGrid = weakGrid;
        if (!strongGrid)
            return;
        IGRefreshControl *control = SPKExploreGridRefreshControl(strongGrid, nil);
        if (!sSPKExploreTapSpinnerStarted && control.refreshState == 0 && [control respondsToSelector:@selector(startLoadingAnimated:)])
            [control startLoadingAnimated:YES];
        SPKLog(@"Explore", @"[Sparkle] Explore tab tap: refresh confirmed");
        sSPKExploreRunningConfirmedRefresh = YES;
        [(IGExploreGridViewController *)strongGrid _handleRefreshControlTriggered:control];
        sSPKExploreRunningConfirmedRefresh = NO;
    }
        cancelHandler:^{
            sSPKExplorePromptPending = NO;
            sSPKExploreTapPromptToken++;
            IGRefreshControl *control = SPKExploreGridRefreshControl(weakGrid, nil);
            if ([control respondsToSelector:@selector(finishLoading)])
                [control finishLoading];
            SPKLog(@"Explore", @"[Sparkle] Explore tab tap: refresh cancelled");
        }
        title:SPKL(@"EXPLORE_REFRESH_CONFIRM_PROMPT_TITLE")
        message:SPKL(@"EXPLORE_REFRESH_CONFIRM_PROMPT_MESSAGE")];

    SPKExploreScrollGridToTop(explore, @"scrolling to the top, asking with the spinner");
    SPKExploreStartTapSpinnerWhenAtTop(grid, token, 40);
}

%group SPKExploreRefreshControlsHooks

%hook IGExploreViewController

- (void)scrollToTopOnTappedTabBar {
    if (CACurrentMediaTime() < sSPKExploreSkipTabTapUntil) {
        SPKLog(@"Explore", @"[Sparkle] Explore tab tap: skipped Instagram's action, search is opening");
        return;
    }
    if (SPKExploreCurrentTabTapAction() != SPKExploreTabTapActionKindDefault) {
        SPKExploreScrollGridToTop(self, @"scrolled to the top without a refresh");
        return;
    }
    if (sSPKExploreRunningConfirmedRefresh || ![SPKUtils getBoolPref:kSPKExploreConfirmRefreshKey]) {
        SPKExploreLogRefreshCaller(@"tab tap");
        %orig;
        return;
    }
    // The tab tap reloads the grid without going through the refresh control,
    // so it is asked about here, the same way as a re-tap on the feed.
    if (sSPKExplorePromptPending)
        return;
    SPKExploreConfirmTabRefresh(self);
}

%end

%hook IGExploreGridViewController

- (void)_handleRefreshControlTriggered:(id)sender {
    if (sSPKExploreRunningConfirmedRefresh || ![SPKUtils getBoolPref:kSPKExploreConfirmRefreshKey] ||
        !SPKExploreIsMainGrid((UIViewController *)self)) {
        %orig;
        return;
    }
    SPKExploreLogRefreshCaller(@"grid refresh");
    // A second trigger while asking belongs to the same refresh.
    if (sSPKExplorePromptPending)
        return;

    id control = SPKExploreGridRefreshControl(self, sender);
    __weak id weakSelf = self;
    sSPKExplorePromptPending = YES;
    [SPKUtils showConfirmation:^{
        sSPKExplorePromptPending = NO;
        id grid = weakSelf;
        if (!grid)
            return;
        sSPKExploreRunningConfirmedRefresh = YES;
        ((void (*)(id, SEL, id))objc_msgSend)(grid, @selector(_handleRefreshControlTriggered:), sender);
        sSPKExploreRunningConfirmedRefresh = NO;
    }
        cancelHandler:^{
            sSPKExplorePromptPending = NO;
            if ([control respondsToSelector:@selector(finishLoading)])
                ((void (*)(id, SEL))objc_msgSend)(control, @selector(finishLoading));
        }
        title:SPKL(@"EXPLORE_REFRESH_CONFIRM_PROMPT_TITLE")
        message:SPKL(@"EXPLORE_REFRESH_CONFIRM_PROMPT_MESSAGE")];
}

%end

%end

// Installed regardless of the settings: both are read at call time.
void SPKInstallExploreRefreshControlsHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKExploreRefreshControlsHooks);
    });
}
