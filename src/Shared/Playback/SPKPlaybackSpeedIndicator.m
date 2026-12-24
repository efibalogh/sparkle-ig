#import "SPKPlaybackSpeedIndicator.h"

#import <objc/runtime.h>

#import "../UI/SPKChrome.h"
#import "../i18n/SPKStrings.h"
#import "SPKPlaybackSpeedStore.h"

static const void *kSPKPlaybackSpeedIndicatorLabelKey = &kSPKPlaybackSpeedIndicatorLabelKey;

UILabel *SPKPlaybackSpeedIndicatorLabel(UIButton *indicator) {
    return indicator ? objc_getAssociatedObject(indicator, kSPKPlaybackSpeedIndicatorLabelKey) : nil;
}

UIButton *SPKPlaybackSpeedIndicatorCreate(void) {
    // The button stays the tap target; only the visible text is redacted.
    UIButton *indicator = [UIButton buttonWithType:UIButtonTypeCustom];
    indicator.adjustsImageWhenHighlighted = NO;
    indicator.accessibilityLabel = SPKL(@"PLAYBACK_PANEL_OPEN_ACCESSIBILITY_LABEL");

    SPKChromeCanvas *canvas = [[SPKChromeCanvas alloc] init];
    canvas.userInteractionEnabled = NO;
    [indicator addSubview:canvas];

    UILabel *label = [UILabel new];
    label.font = [UIFont monospacedDigitSystemFontOfSize:16.0 weight:UIFontWeightBold]; // spk-font-fixed: sits among Instagram's fixed-size glyphs
    label.textColor = UIColor.whiteColor;
    label.textAlignment = NSTextAlignmentCenter;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    // Matches the shadow Instagram puts under its glyphs over bright video.
    label.layer.shadowColor = UIColor.blackColor.CGColor;
    label.layer.shadowOpacity = 0.24;
    label.layer.shadowRadius = 1.8;
    label.layer.shadowOffset = CGSizeMake(0.0, 1.0);
    label.layer.masksToBounds = NO;
    [canvas.contentContainer addSubview:label];

    // Pinned to the canvas itself, never to contentContainer: the canvas
    // re-parents its children once the secure layer materialises.
    [NSLayoutConstraint activateConstraints:@[
        [canvas.leadingAnchor constraintEqualToAnchor:indicator.leadingAnchor],
        [canvas.trailingAnchor constraintEqualToAnchor:indicator.trailingAnchor],
        [canvas.topAnchor constraintEqualToAnchor:indicator.topAnchor],
        [canvas.bottomAnchor constraintEqualToAnchor:indicator.bottomAnchor],
        [label.centerXAnchor constraintEqualToAnchor:canvas.centerXAnchor],
        [label.centerYAnchor constraintEqualToAnchor:canvas.centerYAnchor],
    ]];
    objc_setAssociatedObject(indicator, kSPKPlaybackSpeedIndicatorLabelKey, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return indicator;
}

void SPKPlaybackSpeedIndicatorSetSpeed(UIButton *indicator, double speed) {
    UILabel *label = SPKPlaybackSpeedIndicatorLabel(indicator);
    NSString *text = SPKPlaybackSpeedLabel(speed);
    if (![label.text isEqualToString:text]) {
        [UIView performWithoutAnimation:^{
            label.text = text;
            [indicator layoutIfNeeded];
        }];
    }
    indicator.accessibilityValue = text;
}
