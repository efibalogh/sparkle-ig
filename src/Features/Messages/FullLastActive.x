// Full Last Active — rewrites the chat header presence subtitle
// ("Active 2h ago") into an absolute timestamp ("Active at 1:15 AM").
//
// Instagram already delivers the recipient's exact last-active date to the
// client (the thread view model carries `lastActiveTime`); it just renders it
// as a relative string. No extra tracking — only the label Instagram already
// shows is reformatted.
//
// Controlled by a single tri-state pref `msgs_last_active_format`:
//   "off"      — feature disabled (hooks installed but inert)
//   "smart"    — time alone for today, "yesterday", then the date
//   "datetime" — always shows the date and time
//
// Reciprocity note: when your own activity status is off, the server withholds
// others' presence entirely, so there is nothing to reformat.

#import "../../InstagramHeaders.h"
#import "SPKStrings.h"
#import "../../Utils.h"
#import <objc/runtime.h>

// Inside Instagram's "Active now" window its own string is left alone.
static const NSTimeInterval kSPKActiveNowWindow = 300.0;

static BOOL SPKLastActiveEnabled(void) {
    NSString *style = [SPKUtils getStringPref:@"msgs_last_active_format"] ?: @"off";
    return ![style isEqualToString:@"off"];
}

// Locale-aware wordings, full first. The shorter one is only used on builds
// without the subtitle marquee (410), where wider text is cut off.
static NSArray<NSString *> *SPKLastActiveCandidates(NSDate *date) {
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDate *now = [NSDate date];
    BOOL smart = [([SPKUtils getStringPref:@"msgs_last_active_format"] ?: @"smart") isEqualToString:@"smart"];
    NSString *time = [SPKUtils spk_formattedTime:date];
    if (!time.length)
        return nil;

    if (smart && [cal isDate:date inSameDayAsDate:now])
        return @[ [NSString stringWithFormat:SPKL(@"MESSAGES_LAST_ACTIVE_STATUS_TIME_FORMAT"), time] ];
    if (smart && [cal isDateInYesterday:date])
        return @[ [NSString stringWithFormat:SPKL(@"MESSAGES_LAST_ACTIVE_STATUS_YESTERDAY_FORMAT"), time],
                  [NSString stringWithFormat:SPKL(@"MESSAGES_LAST_ACTIVE_STATUS_YESTERDAY_SHORT_FORMAT"), time] ];

    BOOL sameYear = [cal component:NSCalendarUnitYear fromDate:date] == [cal component:NSCalendarUnitYear fromDate:now];
    NSString *day = [SPKUtils spk_formattedDate:date includingYear:!sameYear];
    if (!day.length)
        return nil;
    return @[ [NSString stringWithFormat:SPKL(@"MESSAGES_LAST_ACTIVE_STATUS_DATE_TIME_FORMAT"), day, time],
              [NSString stringWithFormat:SPKL(@"MESSAGES_LAST_ACTIVE_STATUS_DATE_TIME_SHORT_FORMAT"), day, time] ];
}

static id SPKIvarObject(id object, const char *name) {
    if (!object)
        return nil;
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    return ivar ? object_getIvar(object, ivar) : nil;
}

static id SPKSafeValue(id object, NSString *key) {
    if (!object)
        return nil;
    @try {
        return [object valueForKey:key];
    } @catch (__unused NSException *e) {
        return nil;
    }
}

// The thread view model holding `lastActiveTime` hangs off the title view's
// delegate. 455+: the Swift navigation bar controller's `stateProvider`
// (no underscore) → `viewModel`. 410: the thread view controller is the
// delegate and holds it as `_viewModel`. Threads without a real time (groups
// report the epoch) and future dates are ignored.
static NSDate *SPKLastActiveDate(IGDirectLeftAlignedTitleView *titleView) {
    id delegate = [titleView delegate];
    id stateProvider = SPKIvarObject(delegate, "stateProvider") ?: SPKIvarObject(delegate, "_stateProvider");
    id viewModel = SPKSafeValue(stateProvider, @"viewModel") ?: SPKIvarObject(delegate, "_viewModel");
    id value = SPKSafeValue(viewModel, @"lastActiveTime");
    NSTimeInterval t = 0.0;
    if ([value isKindOfClass:[NSDate class]])
        t = [(NSDate *)value timeIntervalSince1970];
    else if ([value isKindOfClass:[NSNumber class]])
        t = [value doubleValue] > 1e12 ? [value doubleValue] / 1000.0 : [value doubleValue];  // ms or s
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:t];
    BOOL plausible = t > 1420070400.0 /* 2015-01-01 */ && t < [NSDate date].timeIntervalSince1970 + 86400.0;
    return plausible ? date : nil;
}

// 455+ flags whether the subtitle currently shows presence, so a rotating
// username is never overwritten. 410 has no flag.
static BOOL SPKTitleViewShowsPresence(IGDirectLeftAlignedTitleView *titleView) {
    Ivar ivar = class_getInstanceVariable(object_getClass(titleView), "_isPresenceSubtitle");
    return ivar ? *(BOOL *)((uint8_t *)(__bridge void *)titleView + ivar_getOffset(ivar)) : YES;
}

// MARK: - Subtitle label text substitution
//
// Instagram measures the subtitle label right after writing its text and, when
// it is wider than the ~120pt slot, scrolls it with its own marquee (as it does
// for a long group-chat subtitle). A rewrite after that leaves the label sized
// for Instagram's shorter string and cuts the timestamp off. So the header's
// two subtitle labels move onto a private subclass whose setter swaps the
// timestamp in before Instagram measures.

@interface SPKLastActiveTitleViewRef : NSObject
@property (nonatomic, weak) IGDirectLeftAlignedTitleView *titleView;
@end

@implementation SPKLastActiveTitleViewRef
@end

static const void *kSPKLastActiveTitleViewRefKey = &kSPKLastActiveTitleViewRefKey;

static NSAttributedString *SPKSubstitutedSubtitleText(UILabel *label, NSAttributedString *incoming) {
    if (!SPKLastActiveEnabled() || incoming.length == 0)
        return nil;
    IGDirectLeftAlignedTitleView *titleView = [objc_getAssociatedObject(label, kSPKLastActiveTitleViewRefKey) titleView];
    if (!titleView || !SPKTitleViewShowsPresence(titleView))
        return nil;
    NSDate *date = SPKLastActiveDate(titleView);
    if (!date || [[NSDate date] timeIntervalSinceDate:date] < kSPKActiveNowWindow)
        return nil;

    NSArray<NSString *> *candidates = SPKLastActiveCandidates(date);
    if ([candidates containsObject:incoming.string])
        return nil;
    NSMutableDictionary *attrs = [[incoming attributesAtIndex:0 effectiveRange:NULL] mutableCopy];
    if (!attrs[NSFontAttributeName] && label.font)
        attrs[NSFontAttributeName] = label.font;
    // Builds with the marquee scroll long text natively; 410 gets the longest
    // wording that fits the label.
    BOOL hasMarquee = class_getInstanceVariable(object_getClass(titleView), "_subtitleMarquee") != NULL;
    CGFloat maxWidth = hasMarquee ? 0.0 : CGRectGetWidth(label.bounds);
    for (NSString *candidate in candidates) {
        NSAttributedString *replacement = [[NSAttributedString alloc] initWithString:candidate attributes:attrs];
        if (maxWidth <= 0.0 || ceil(replacement.size.width) <= maxWidth || candidate == candidates.lastObject)
            return replacement;
    }
    return nil;
}

static void SPKLastActiveLabelSetAttributedText(UILabel *self, SEL _cmd, NSAttributedString *text) {
    Class original = class_getSuperclass(object_getClass(self));
    void (*orig)(id, SEL, NSAttributedString *) = (void *)class_getMethodImplementation(original, _cmd);
    NSAttributedString *replacement = [text isKindOfClass:[NSAttributedString class]] ? SPKSubstitutedSubtitleText(self, text) : nil;
    orig(self, _cmd, replacement ?: text);
}

// Report the original class, as KVO does.
static Class SPKLastActiveLabelClass(id self, SEL _cmd) {
    return class_getSuperclass(object_getClass(self));
}

static Class SPKLastActiveLabelSubclass(Class original) {
    NSString *name = [NSString stringWithFormat:@"SPKLastActiveLabel_%s", class_getName(original)];
    Class subclass = NSClassFromString(name);
    if (subclass)
        return subclass;
    subclass = objc_allocateClassPair(original, name.UTF8String, 0);
    if (!subclass)
        return nil;
    class_addMethod(subclass, @selector(setAttributedText:), (IMP)SPKLastActiveLabelSetAttributedText,
                    method_getTypeEncoding(class_getInstanceMethod(original, @selector(setAttributedText:))));
    class_addMethod(subclass, @selector(class), (IMP)SPKLastActiveLabelClass,
                    method_getTypeEncoding(class_getInstanceMethod(original, @selector(class))));
    objc_registerClassPair(subclass);
    return subclass;
}

static void SPKAdoptSubtitleLabel(IGDirectLeftAlignedTitleView *titleView, const char *ivarName) {
    UILabel *label = SPKIvarObject(titleView, ivarName);
    // Skip non-labels, labels already adopted, and labels under another
    // dynamic subclass (KVO).
    if (![label isKindOfClass:[UILabel class]] || object_getClass(label) != [label class])
        return;
    Class subclass = SPKLastActiveLabelSubclass(object_getClass(label));
    if (!subclass)
        return;
    SPKLastActiveTitleViewRef *ref = [SPKLastActiveTitleViewRef new];
    ref.titleView = titleView;
    objc_setAssociatedObject(label, kSPKLastActiveTitleViewRefKey, ref, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    object_setClass(label, subclass);
}

%group SPKFullLastActiveHooks

%hook IGDirectLeftAlignedTitleView

// Adopt the labels before Instagram writes the first subtitle.
- (void)setTitleViewModel:(id)titleViewModel {
    SPKAdoptSubtitleLabel(self, "_subtitleLabel");
    SPKAdoptSubtitleLabel(self, "_transitionalSubtitleLabel");
    %orig;
}

%end

%end

// Installed regardless of the pref: the setter re-checks it on every write, so
// switching the format applies on the header's next update without a restart.
// The pref is per account, so an install-time check would also pin the launch
// account's choice.
void SPKInstallFullLastActiveHooksIfEnabled(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKFullLastActiveHooks);
    });
}
