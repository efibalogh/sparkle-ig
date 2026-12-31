#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "../../Utils.h"
#import "ExternalShareOptionHiding.h"
#import "HideMuse.h"

// Muse is Instagram's AI app (internally "Hatch"). It is region gated and its
// surfaces are Swift classes, so every hook here binds by runtime class name and
// does nothing on builds (410) or regions without it. Toggles are read at call
// time, so they apply without a restart.

static NSString *const kSPKHideMuseShareSheetKey = @"general_hide_muse_share_sheet";
static NSString *const kSPKHideMuseProfileButtonKey = @"general_hide_muse_profile_button";

static Class SPKHideMuseShareGridTargetClass(void) {
    static Class cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = SPKResolveIGClass(@"IGExternalShareOptions.IGExternalShareHatchGridTarget", nil);
    });
    return cls;
}

static Class SPKHideMuseShareOptionsViewClass(void) {
    static Class cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = SPKResolveIGClass(@"IGExternalShareOptions.IGExternalShareOptionsView", nil);
    });
    return cls;
}

static Class SPKHideMuseProfileItemsControllerClass(void) {
    static Class cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = SPKResolveIGClass(@"IGProfileNavigation.IGProfileNavigationItemsController", nil);
    });
    return cls;
}

static Class SPKHideMuseBadgedButtonClass(void) {
    static Class cls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = SPKResolveIGClass(@"IGProfileNavigation.IGBadgedNavigationButton", nil);
    });
    return cls;
}

BOOL SPKHideMuseShareSheetIsAvailable(void) {
    return SPKHideMuseShareGridTargetClass() != Nil;
}

BOOL SPKHideMuseProfileButtonIsAvailable(void) {
    return SPKHideMuseProfileItemsControllerClass() != Nil &&
           [SPKHideMuseProfileItemsControllerClass() instancesRespondToSelector:NSSelectorFromString(@"onMuseButtonTapped")];
}

static BOOL SPKHideMuseShareSheetEnabled(void) {
    return [SPKUtils getBoolPref:kSPKHideMuseShareSheetKey];
}

static BOOL SPKHideMuseProfileButtonEnabled(void) {
    return [SPKUtils getBoolPref:kSPKHideMuseProfileButtonKey];
}

#pragma mark - Share sheet

// The share sheet's Muse destination. The sheet hosts it as a custom grid target
// through an ObjC protocol, so the recipient list asks it whether it belongs in
// the default list and whether it matches a search.
static BOOL (*orig_museGridTargetIsHidden)(id, SEL) = NULL;
static BOOL replaced_museGridTargetIsHidden(id self, SEL _cmd) {
    if (SPKHideMuseShareSheetEnabled()) {
        static dispatch_once_t logToken;
        dispatch_once(&logToken, ^{
            SPKLog(@"General", @"[Sparkle] Hiding muse: share sheet grid target");
        });
        return YES;
    }
    return orig_museGridTargetIsHidden(self, _cmd);
}

static BOOL (*orig_museGridTargetMatchesSearch)(id, SEL, id) = NULL;
static BOOL replaced_museGridTargetMatchesSearch(id self, SEL _cmd, id query) {
    if (SPKHideMuseShareSheetEnabled())
        return NO;
    return orig_museGridTargetMatchesSearch(self, _cmd, query);
}

// The external share row (Add to story, Muse, WhatsApp, ...). Destinations are
// matched by the analytics name Instagram logs for them, never by the label.
static BOOL SPKHideMuseIsMuseShareOption(NSString *loggingName) {
    // Exact names only: the binary carries many muse_/hatch_ analytics names
    // (avatar story shares among them) that are not the Muse destination.
    return [loggingName isEqualToString:@"muse"] || [loggingName isEqualToString:@"hatch"];
}

static void (*orig_shareOptionsViewLayoutSubviews)(UIView *, SEL) = NULL;
static void replaced_shareOptionsViewLayoutSubviews(UIView *self, SEL _cmd) {
    if (!SPKHideMuseShareSheetEnabled()) {
        orig_shareOptionsViewLayoutSubviews(self, _cmd);
        return;
    }
    NSArray<UIView *> *excluded = SPKExternalShareOptionsViewExcludeMatching(self, ^BOOL(NSString *loggingName) {
        return SPKHideMuseIsMuseShareOption(loggingName);
    });
    orig_shareOptionsViewLayoutSubviews(self, _cmd);
    NSUInteger hidden = excluded.count;
    NSUInteger collapsed = SPKExternalShareOptionsViewFinishExcluding(excluded);
    // Instagram's stack layout honors hiddenFromLayout (458), so the fallback
    // should never run. Log once when it does, and once per launch otherwise.
    static BOOL loggedHidden, loggedFallback;
    if (collapsed > 0 && !loggedFallback) {
        loggedFallback = YES;
        SPKLog(@"General", @"[Sparkle] Hiding muse: layout ignored hiddenFromLayout, collapsed %lu by hand", (unsigned long)collapsed);
    } else if (hidden > 0 && !loggedHidden) {
        loggedHidden = YES;
        SPKLog(@"General", @"[Sparkle] Hiding muse: share row destination");
    }
}

#pragma mark - Profile navigation bar

static BOOL SPKHideMuseControlTargetsMuse(UIControl *control) {
    for (id target in control.allTargets) {
        NSArray<NSString *> *actions = [control actionsForTarget:target forControlEvent:control.allControlEvents];
        for (NSString *action in actions) {
            if ([action isEqualToString:@"onMuseButtonTapped"])
                return YES;
        }
    }
    return NO;
}

// The Muse button is built with the controller's onMuseButtonTapped action, so
// it is recognized by that wiring rather than by its icon or label.
static BOOL SPKHideMuseViewIsMuseButton(UIView *view, NSUInteger depth) {
    if (!view || depth > 3)
        return NO;
    if ([view isKindOfClass:UIControl.class] && SPKHideMuseControlTargetsMuse((UIControl *)view))
        return YES;
    for (UIView *subview in view.subviews) {
        if (SPKHideMuseViewIsMuseButton(subview, depth + 1))
            return YES;
    }
    return NO;
}

static BOOL SPKHideMuseBarItemIsMuse(id item) {
    if (![item isKindOfClass:UIBarButtonItem.class])
        return NO;
    UIBarButtonItem *barItem = item;
    if (barItem.action && [NSStringFromSelector(barItem.action) isEqualToString:@"onMuseButtonTapped"])
        return YES;
    return SPKHideMuseViewIsMuseButton(barItem.customView, 0);
}

static id (*orig_profileNavGenerateBarButtonItems)(id, SEL, id, long long) = NULL;
static id replaced_profileNavGenerateBarButtonItems(id self, SEL _cmd, id items, long long placement) {
    id result = orig_profileNavGenerateBarButtonItems(self, _cmd, items, placement);
    if (!SPKHideMuseProfileButtonEnabled() || ![result isKindOfClass:NSArray.class])
        return result;
    NSArray *list = result;
    NSIndexSet *muse = [list indexesOfObjectsPassingTest:^BOOL(id item, NSUInteger idx, BOOL *stop) {
        return SPKHideMuseBarItemIsMuse(item);
    }];
    if (muse.count == 0)
        return result;
    SPKLog(@"General", @"[Sparkle] Hiding muse: profile nav button (placement %lld)", placement);
    NSMutableArray *filtered = [list mutableCopy];
    [filtered removeObjectsAtIndexes:muse];
    return [filtered copy];
}

// Fallback for a Muse button placed outside generateBarButtonItems:placement:
// (Instagram reveals it after a delay on some accounts): keep it hidden in place.
static const void *kSPKHideMuseButtonStateKey = &kSPKHideMuseButtonStateKey;

static void (*orig_badgedButtonLayoutSubviews)(UIView *, SEL) = NULL;
static void replaced_badgedButtonLayoutSubviews(UIView *self, SEL _cmd) {
    orig_badgedButtonLayoutSubviews(self, _cmd);
    NSNumber *state = objc_getAssociatedObject(self, kSPKHideMuseButtonStateKey);
    if (!SPKHideMuseProfileButtonEnabled()) {
        // Turned off while the button was hidden here: give it back.
        if (state.boolValue && self.hidden)
            self.hidden = NO;
        return;
    }
    if (!state) {
        state = @(SPKHideMuseViewIsMuseButton(self, 0));
        // Only cache once the button is wired, so an early layout pass before
        // its target is attached does not stick as "not Muse".
        BOOL wired = NO;
        for (UIView *subview in self.subviews) {
            if ([subview isKindOfClass:UIControl.class] && ((UIControl *)subview).allTargets.count > 0)
                wired = YES;
        }
        if (wired || state.boolValue)
            objc_setAssociatedObject(self, kSPKHideMuseButtonStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (state.boolValue && !self.hidden) {
        SPKLog(@"General", @"[Sparkle] Hiding muse: profile nav button view (fallback)");
        self.hidden = YES;
    }
}

#pragma mark - Profile navigation items

// Where the profile's buttons are navigation bar items (the foldable's vertical
// bar wraps each in its own container), hiding the button view leaves its empty
// slot in the glass pill, so the Muse item itself comes out of the navigation
// item. It is kept, with the item that followed it, to put it back when the
// setting is turned off and the bar has not been rebuilt in the meantime.
static NSString *const kSPKHideMuseButtonIdentifier = @"profile-muse-button";
static const void *kSPKHideMuseRemovedItemKey = &kSPKHideMuseRemovedItemKey;
static const void *kSPKHideMuseRemovedFollowerKey = &kSPKHideMuseRemovedFollowerKey;
static const void *kSPKHideMuseRemovedIndexKey = &kSPKHideMuseRemovedIndexKey;
static const void *kSPKHideMuseRemovedLeftKey = &kSPKHideMuseRemovedLeftKey;
static const void *kSPKHideMuseAppliedItemsKey = &kSPKHideMuseAppliedItemsKey;
static const void *kSPKHideMuseCheckedItemsKey = &kSPKHideMuseCheckedItemsKey;
static BOOL sSPKHideMuseEverRemoved = NO;

static BOOL SPKHideMuseNavigationItemIsMuse(UIBarButtonItem *item) {
    if (SPKHideMuseBarItemIsMuse(item))
        return YES;
    UIView *custom = item.customView;
    if (!custom)
        return NO;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:custom];
    for (NSUInteger i = 0; i < queue.count && i < 40; i++) {
        UIView *view = queue[i];
        // Instagram's automation identifier, not localized copy.
        if ([view.accessibilityIdentifier isEqualToString:kSPKHideMuseButtonIdentifier] ||
            [view.accessibilityLabel isEqualToString:kSPKHideMuseButtonIdentifier])
            return YES;
        [queue addObjectsFromArray:view.subviews];
    }
    return NO;
}

static NSArray<UIBarButtonItem *> *SPKHideMuseItems(UINavigationItem *navigationItem, BOOL left) {
    return (left ? navigationItem.leftBarButtonItems : navigationItem.rightBarButtonItems) ?: @[];
}

static void SPKHideMuseSetItems(UINavigationItem *navigationItem, BOOL left, NSArray<UIBarButtonItem *> *items) {
    if (left)
        navigationItem.leftBarButtonItems = items;
    else
        navigationItem.rightBarButtonItems = items;
}

static void SPKHideMuseForgetRemoved(UINavigationItem *navigationItem) {
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedItemKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedFollowerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedIndexKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedLeftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseAppliedItemsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL SPKHideMuseRemoveFromSide(UINavigationItem *navigationItem, BOOL left) {
    NSArray<UIBarButtonItem *> *items = SPKHideMuseItems(navigationItem, left);
    NSUInteger index = [items indexOfObjectPassingTest:^BOOL(UIBarButtonItem *item, __unused NSUInteger idx, __unused BOOL *stop) {
        return SPKHideMuseNavigationItemIsMuse(item);
    }];
    if (index == NSNotFound)
        return NO;
    NSMutableArray<UIBarButtonItem *> *remaining = [items mutableCopy];
    [remaining removeObjectAtIndex:index];
    UIBarButtonItem *follower = index < remaining.count ? remaining[index] : nil;
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedItemKey, items[index], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedFollowerKey, follower, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedIndexKey, @(index), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(navigationItem, kSPKHideMuseRemovedLeftKey, @(left), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    SPKHideMuseSetItems(navigationItem, left, remaining);
    // What the item reads back as after the removal, so a later rebuild by
    // Instagram is recognized and the stale item is not put back into it.
    objc_setAssociatedObject(navigationItem, kSPKHideMuseAppliedItemsKey, SPKHideMuseItems(navigationItem, left), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    sSPKHideMuseEverRemoved = YES;
    SPKLog(@"General", @"[Sparkle] Hiding muse: profile navigation item (%@)", left ? @"left" : @"right");
    return YES;
}

static void SPKHideMuseRestore(UINavigationItem *navigationItem) {
    UIBarButtonItem *removed = objc_getAssociatedObject(navigationItem, kSPKHideMuseRemovedItemKey);
    if (!removed)
        return;
    BOOL left = [objc_getAssociatedObject(navigationItem, kSPKHideMuseRemovedLeftKey) boolValue];
    NSUInteger index = [objc_getAssociatedObject(navigationItem, kSPKHideMuseRemovedIndexKey) unsignedIntegerValue];
    UIBarButtonItem *follower = objc_getAssociatedObject(navigationItem, kSPKHideMuseRemovedFollowerKey);
    NSArray<UIBarButtonItem *> *applied = objc_getAssociatedObject(navigationItem, kSPKHideMuseAppliedItemsKey);
    SPKHideMuseForgetRemoved(navigationItem);
    NSArray<UIBarButtonItem *> *items = SPKHideMuseItems(navigationItem, left);
    // Rebuilt since the removal (a fold, a reveal): the saved item belongs to the
    // old layout, and Instagram's own rebuild brings Muse back.
    if (![items isEqualToArray:applied ?: @[]])
        return;
    for (UIBarButtonItem *item in items) {
        if (SPKHideMuseNavigationItemIsMuse(item))
            return;
    }
    NSMutableArray<UIBarButtonItem *> *restored = [items mutableCopy];
    // Anchored on its old neighbor, so other hidden buttons coming and going do
    // not shift it out of order.
    NSUInteger followerIndex = follower ? [restored indexOfObjectIdenticalTo:follower] : NSNotFound;
    NSUInteger insertAt = followerIndex != NSNotFound ? followerIndex : (follower ? MIN(index, restored.count) : restored.count);
    [restored insertObject:removed atIndex:insertAt];
    SPKHideMuseSetItems(navigationItem, left, restored);
}

static void SPKHideMuseApplyToNavigationItem(UINavigationItem *navigationItem, BOOL hide) {
    if (!navigationItem)
        return;
    if (!hide) {
        SPKHideMuseRestore(navigationItem);
        objc_setAssociatedObject(navigationItem, kSPKHideMuseCheckedItemsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    // Layout runs often; only look again once the items have changed.
    NSArray *current = @[ SPKHideMuseItems(navigationItem, NO), SPKHideMuseItems(navigationItem, YES) ];
    NSArray *checked = objc_getAssociatedObject(navigationItem, kSPKHideMuseCheckedItemsKey);
    if ([checked isEqualToArray:current])
        return;
    if (!SPKHideMuseRemoveFromSide(navigationItem, NO))
        SPKHideMuseRemoveFromSide(navigationItem, YES);
    current = @[ SPKHideMuseItems(navigationItem, NO), SPKHideMuseItems(navigationItem, YES) ];
    objc_setAssociatedObject(navigationItem, kSPKHideMuseCheckedItemsKey, current, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void SPKHideMuseApplyToProfile(UIViewController *vc) {
    if (!vc)
        return;
    BOOL hide = SPKHideMuseProfileButtonEnabled();
    if (!hide && !sSPKHideMuseEverRemoved)
        return;
    // The bar can host the items on a container's navigation item, so walk up to
    // the controller the navigation stack holds, and no further.
    UINavigationController *stack = vc.navigationController;
    if (!stack) {
        SPKHideMuseApplyToNavigationItem(vc.navigationItem, hide);
        return;
    }
    for (UIViewController *current = vc; current && current != stack; current = current.parentViewController) {
        if ([current isKindOfClass:UITabBarController.class])
            break;
        SPKHideMuseApplyToNavigationItem(current.navigationItem, hide);
        if (current.parentViewController == stack)
            break;
    }
}

static void (*orig_profileViewDidLayoutSubviews)(UIViewController *, SEL) = NULL;
static void replaced_profileViewDidLayoutSubviews(UIViewController *self, SEL _cmd) {
    orig_profileViewDidLayoutSubviews(self, _cmd);
    SPKHideMuseApplyToProfile(self);
}

static void (*orig_profileViewDidAppear)(UIViewController *, SEL, BOOL) = NULL;
static void replaced_profileViewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    orig_profileViewDidAppear(self, _cmd, animated);
    SPKHideMuseApplyToProfile(self);
}

// Instagram rebuilds the items here when the delayed Muse reveal lands, which
// does not always lay out the profile's view again.
static void (*orig_profileItemsDidChangeLayout)(UIViewController *, SEL, id) = NULL;
static void replaced_profileItemsDidChangeLayout(UIViewController *self, SEL _cmd, id controller) {
    orig_profileItemsDidChangeLayout(self, _cmd, controller);
    __weak UIViewController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        SPKHideMuseApplyToProfile(weakSelf);
    });
}

#pragma mark - Install

static void SPKHideMuseHook(Class cls, NSString *selectorName, void *replacement, void **original) {
    SEL selector = NSSelectorFromString(selectorName);
    if (!cls || !class_getInstanceMethod(cls, selector))
        return;
    MSHookMessageEx(cls, selector, (IMP)replacement, (IMP *)original);
}

void SPKInstallHideMuseHooksIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class gridTarget = SPKHideMuseShareGridTargetClass();
        if (gridTarget) {
            SPKHideMuseHook(gridTarget, @"isHiddenFromDefaultList", (void *)replaced_museGridTargetIsHidden, (void **)&orig_museGridTargetIsHidden);
            SPKHideMuseHook(gridTarget, @"matchesSearchQuery:", (void *)replaced_museGridTargetMatchesSearch, (void **)&orig_museGridTargetMatchesSearch);
            SPKHideMuseHook(SPKHideMuseShareOptionsViewClass(), @"layoutSubviews", (void *)replaced_shareOptionsViewLayoutSubviews, (void **)&orig_shareOptionsViewLayoutSubviews);
        }
        if (SPKHideMuseProfileButtonIsAvailable()) {
            SPKHideMuseHook(SPKHideMuseProfileItemsControllerClass(), @"generateBarButtonItems:placement:", (void *)replaced_profileNavGenerateBarButtonItems, (void **)&orig_profileNavGenerateBarButtonItems);
            SPKHideMuseHook(SPKHideMuseBadgedButtonClass(), @"layoutSubviews", (void *)replaced_badgedButtonLayoutSubviews, (void **)&orig_badgedButtonLayoutSubviews);
            Class profileVC = objc_getClass("IGProfileViewController");
            SPKHideMuseHook(profileVC, @"viewDidLayoutSubviews", (void *)replaced_profileViewDidLayoutSubviews, (void **)&orig_profileViewDidLayoutSubviews);
            SPKHideMuseHook(profileVC, @"viewDidAppear:", (void *)replaced_profileViewDidAppear, (void **)&orig_profileViewDidAppear);
            SPKHideMuseHook(profileVC, @"navigationItemsControllerDidChangeItemsLayout:", (void *)replaced_profileItemsDidChangeLayout, (void **)&orig_profileItemsDidChangeLayout);
        }
    });
}
