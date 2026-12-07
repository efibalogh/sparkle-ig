#import "../../InstagramHeaders.h"
#import "../../Utils.h"
#import "../../Shared/Account/SPKAccountManager.h"
#import <objc/runtime.h>

// Instagram hides the loading shimmer itself once the grid loads, and shows or
// hides the grid as it needs to. Writing hidden = NO on every appear with the
// setting off re-showed the loading shimmer over a loaded grid after coming back
// from a post or reel. So Sparkle only writes hidden = YES while the setting is
// on, and writes hidden = NO only to undo its own earlier hide.
static char kSPKExploreGridHiddenBySparkleKey;

static void SPKApplyExploreGridHidden(UIView *view, BOOL hide) {
    if (!view)
        return;
    BOOL hiddenBySparkle = [objc_getAssociatedObject(view, &kSPKExploreGridHiddenBySparkleKey) boolValue];
    if (hide) {
        view.hidden = YES;
        if (!hiddenBySparkle)
            objc_setAssociatedObject(view, &kSPKExploreGridHiddenBySparkleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (hiddenBySparkle) {
        view.hidden = NO;
        objc_setAssociatedObject(view, &kSPKExploreGridHiddenBySparkleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%group SPKHideExploreGridHooks

%hook IGExploreGridViewController

- (void)viewDidLoad {
    %orig;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(spk_updateExploreGridVisibility)
                                                 name:SPKHideExploreGridPreferenceDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(spk_updateExploreGridVisibility)
                                                 name:SPKAccountDidChangeNotification
                                               object:nil];
    [self spk_updateExploreGridVisibility];
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [self spk_updateExploreGridVisibility];
}

%new
- (void)spk_updateExploreGridVisibility {
    BOOL hidden = [SPKUtils getBoolPref:@"interface_hide_explore_grid"];
    SPKApplyExploreGridHidden(self.viewIfLoaded, hidden);
    SPKLog(@"General", @"[Sparkle] Explore grid visibility updated: %@", hidden ? @"hidden" : @"visible");
}

%end

%hook IGExploreViewController

- (void)viewDidLoad {
    %orig;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(spk_updateExploreShimmerVisibility)
                                                 name:SPKHideExploreGridPreferenceDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(spk_updateExploreShimmerVisibility)
                                                 name:SPKAccountDidChangeNotification
                                               object:nil];
    [self spk_updateExploreShimmerVisibility];
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [self spk_updateExploreShimmerVisibility];
}

%new
- (void)spk_updateExploreShimmerVisibility {
    IGShimmeringGridView *shimmeringGridView = MSHookIvar<IGShimmeringGridView *>(self, "_shimmeringGridView");
    SPKApplyExploreGridHidden(shimmeringGridView, [SPKUtils getBoolPref:@"interface_hide_explore_grid"]);
}

%end

%end

extern "C" void SPKInstallHideExploreGridHooksIfEnabled(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKHideExploreGridHooks);
    });
}
