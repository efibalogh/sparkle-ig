#import "SPKReelsScrollLockViewController.h"

#import "../AssetUtils.h"
#import "../Shared/Gallery/SPKGalleryLockViewController.h"
#import "../Shared/Settings/SPKReelsScrollLockManager.h"
#import "../Shared/UI/SPKFont.h"
#import "../Shared/UI/SPKGlassButton.h"
#import "../Shared/UI/SPKIGAlertPresenter.h"
#import "../Shared/UI/SPKMediaChrome.h"
#import "../Shared/UI/SPKSlideControl.h"
#import "../Shared/UI/SPKSwitch.h"
#import "../Utils.h"
#import "SPKStrings.h"

static NSTimeInterval const kSPKHour = 60.0 * 60.0;
static NSTimeInterval const kSPKDay = 24.0 * 60.0 * 60.0;
static NSInteger const kSPKMaxCustomDays = 365;
// The metrics of an inset grouped list, so the cards match Sparkle's settings pages.
static CGFloat const kSPKLockPageMargin = 16.0;
static CGFloat const kSPKLockCardMargin = 20.0;
static CGFloat const kSPKLockIconSize = 24.0;
static CGFloat const kSPKLockIconSpacing = 16.0;
static CGFloat const kSPKLockLineHeight = 6.0;

static BOOL SPKLockUsesRoundedLists(void) {
    if (@available(iOS 26.0, *))
        return YES;
    return NO;
}

typedef NS_ENUM(NSInteger, SPKLockLength) {
    SPKLockLengthDay,
    SPKLockLengthWeek,
    SPKLockLengthMonth,
    SPKLockLengthCustom,
    SPKLockLengthPermanent,
    SPKLockLengthNone,
};

static UILabel *SPKLockLabel(NSString *text, SPKFontStyle style, UIFontWeight weight, UIColor *color) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.numberOfLines = 0;
    [SPKFont apply:[SPKFont fontForStyle:style weight:weight] to:label];
    return label;
}

static UIImageView *SPKLockIcon(NSString *name, CGFloat size, UIColor *tint) {
    UIImageView *view = [[UIImageView alloc] initWithImage:[SPKAssetUtils instagramIconNamed:name pointSize:size]];
    view.tintColor = tint;
    view.contentMode = UIViewContentModeScaleAspectFit;
    [view.widthAnchor constraintEqualToConstant:size].active = YES;
    [view.heightAnchor constraintEqualToConstant:size].active = YES;
    return view;
}

/// Fades a view out, changes it, then fades it back in, so the old and the new content
/// are never drawn over each other.
static void SPKLockSwapContents(UIView *view, void (^change)(void)) {
    [UIView animateWithDuration:0.12
        delay:0.0
        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionOverrideInheritedDuration
        animations:^{ view.alpha = 0.0; }
        completion:^(__unused BOOL finished) {
            [UIView performWithoutAnimation:change];
            [UIView animateWithDuration:0.22
                                  delay:0.0
                                options:UIViewAnimationOptionCurveEaseOut
                             animations:^{ view.alpha = 1.0; }
                             completion:nil];
        }];
}

#pragma mark - Line

/// Drains towards its leading edge as the wait runs out.
@interface SPKLockLineView : UIView
@property (nonatomic, strong) UIView *fill;
@property (nonatomic) CGFloat fraction;
@end

@implementation SPKLockLineView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [SPKUtils SPKColor_InstagramSecondaryBackground];
        self.layer.cornerRadius = kSPKLockLineHeight / 2.0;
        self.clipsToBounds = YES;
        _fill = [UIView new];
        _fill.backgroundColor = [SPKUtils SPKColor_InstagramBlue];
        _fill.layer.cornerRadius = kSPKLockLineHeight / 2.0;
        [self addSubview:_fill];
        [self.heightAnchor constraintEqualToConstant:kSPKLockLineHeight].active = YES;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat full = self.bounds.size.width;
    // Never shorter than its round ends until it is empty.
    CGFloat width = self.fraction > 0.0 ? MAX(full * self.fraction, kSPKLockLineHeight) : 0.0;
    BOOL rightToLeft = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    self.fill.frame = CGRectMake(rightToLeft ? full - width : 0.0, 0.0, width, self.bounds.size.height);
}

- (void)setFraction:(CGFloat)fraction animated:(BOOL)animated {
    fraction = MIN(MAX(fraction, 0.0), 1.0);
    if (fabs(fraction - self.fraction) < 0.0001)
        return;
    self.fraction = fraction;
    [self setNeedsLayout];
    if (!animated)
        return;
    [UIView animateWithDuration:0.8
                          delay:0.0
         usingSpringWithDamping:1.0
          initialSpringVelocity:0.0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ [self layoutIfNeeded]; }
                     completion:nil];
}

@end

#pragma mark - Length button

/// The value at the end of the length row. The whole row opens its menu.
@interface SPKLockLengthButton : UIButton
@end

@implementation SPKLockLengthButton

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *row = self.superview;
    return row ? [row pointInside:[self convertPoint:point toView:row] withEvent:event] : [super pointInside:point withEvent:event];
}

@end

#pragma mark - Action row

@interface SPKLockActionRow : UIControl
@end

@implementation SPKLockActionRow

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15
                          delay:0.0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self.alpha = highlighted ? 0.5 : 1.0; }
                     completion:nil];
}

@end

#pragma mark - Sheet

@interface SPKReelsScrollLockViewController () <UIAdaptivePresentationControllerDelegate, UIPickerViewDataSource, UIPickerViewDelegate, UIScrollViewDelegate>
@property (nonatomic, copy, nullable) void (^onClose)(BOOL turnedOff);
@property (nonatomic) BOOL turnedOff;
/// Choosing conditions, for a first lock or a stricter one.
@property (nonatomic) BOOL choosing;

// What is chosen but not locked yet.
@property (nonatomic) SPKLockLength length;
@property (nonatomic) NSInteger customDays;
@property (nonatomic) NSInteger customHours;
@property (nonatomic) BOOL wantsPasscode;
@property (nonatomic) BOOL wantsDelay;

@property (nonatomic, strong) UIStackView *titleRow;
@property (nonatomic, strong) UIImageView *titleGlyph;
@property (nonatomic, strong) UILabel *titleLabel;
/// What the title row shows, or is fading towards.
@property (nonatomic, copy, nullable) NSString *headline;
@property (nonatomic) BOOL headlineLocked;
@property (nonatomic, strong) UILabel *countdownLabel;
@property (nonatomic, strong) NSDateComponentsFormatter *countdownFormatter;
@property (nonatomic, strong) SPKLockLineView *line;
@property (nonatomic, strong) UILabel *bodyLabel;
@property (nonatomic, strong) NSLayoutConstraint *bodyLabelHeight;
/// Holds the current page, and the last one while it fades out.
@property (nonatomic, strong) UIView *pageHost;
@property (nonatomic, strong) UIStackView *body;
@property (nonatomic, strong) NSLayoutConstraint *pageBottom;
/// Locking takes a slide, keeping the lock takes a tap. They share one place.
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) SPKSlideControl *slider;
@property (nonatomic, strong) SPKGlassButton *keepButton;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) NSLayoutConstraint *scrollAboveButton;
@property (nonatomic, strong) NSLayoutConstraint *scrollToBottom;
/// Shown only while there is more to scroll to above the button.
@property (nonatomic, strong) UIView *separator;

@property (nonatomic, strong, nullable) SPKLockLengthButton *lengthButton;
@property (nonatomic, strong, nullable) UIPickerView *picker;
@property (nonatomic, strong, nullable) UIView *extrasCard;
@property (nonatomic, strong, nullable) UILabel *waitDetail;
@property (nonatomic, strong, nullable) NSTimer *timer;
/// What the locked page was built for; a different value rebuilds it.
@property (nonatomic, copy, nullable) NSString *shownState;
@end

@implementation SPKReelsScrollLockViewController

+ (void)presentFromViewController:(UIViewController *)presenter onClose:(void (^)(BOOL))onClose {
    SPKReelsScrollLockViewController *page = [self new];
    page.onClose = onClose;
    UINavigationController *navigation = [[SPKChromeNavigationController alloc] initWithRootViewController:page];
    navigation.modalPresentationStyle = UIModalPresentationPageSheet;
    navigation.overrideUserInterfaceStyle = presenter.overrideUserInterfaceStyle;
    navigation.presentationController.delegate = page;
    [presenter presentViewController:navigation animated:YES completion:nil];
}

- (SPKReelsScrollLockManager *)lock {
    return [SPKReelsScrollLockManager sharedManager];
}

#pragma mark - Layout

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SPKUtils SPKColor_InstagramGroupedBackground];
    [self setUpTrailingItems];

    self.titleGlyph = SPKLockIcon(@"unlock_filled", 20.0, [SPKUtils SPKColor_InstagramSecondaryText]);
    self.titleLabel = SPKLockLabel(nil, SPKFontStyleBody, UIFontWeightSemibold, [SPKUtils SPKColor_InstagramPrimaryText]);
    self.titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    self.titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[ self.titleGlyph, self.titleLabel ]];
    self.titleRow.alignment = UIStackViewAlignmentCenter;
    self.titleRow.spacing = 6.0;
    UIStackView *titleBox = [[UIStackView alloc] initWithArrangedSubviews:@[ self.titleRow ]];
    titleBox.axis = UILayoutConstraintAxisVertical;
    titleBox.alignment = UIStackViewAlignmentCenter;

    self.countdownLabel = SPKLockLabel(nil, SPKFontStyleLargeTitle, UIFontWeightBold, [SPKUtils SPKColor_InstagramPrimaryText]);
    [SPKFont apply:[SPKFont scaledFont:[UIFont monospacedDigitSystemFontOfSize:48.0 weight:UIFontWeightBold] forStyle:SPKFontStyleLargeTitle]
                to:self.countdownLabel];
    self.countdownLabel.textAlignment = NSTextAlignmentCenter;
    self.countdownLabel.numberOfLines = 1;
    self.countdownLabel.adjustsFontSizeToFitWidth = YES;
    self.countdownLabel.minimumScaleFactor = 0.5;
    self.countdownLabel.accessibilityTraits = UIAccessibilityTraitUpdatesFrequently;
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.locale = [NSLocale localeWithLocaleIdentifier:[SPKStrings activeLanguage]];
    self.countdownFormatter = [NSDateComponentsFormatter new];
    self.countdownFormatter.calendar = calendar;
    self.countdownFormatter.unitsStyle = NSDateComponentsFormatterUnitsStylePositional;
    self.countdownFormatter.zeroFormattingBehavior = NSDateComponentsFormatterZeroFormattingBehaviorPad;
    self.line = [SPKLockLineView new];

    self.bodyLabel = SPKLockLabel(nil, SPKFontStyleSubheadline, UIFontWeightRegular, [SPKUtils SPKColor_InstagramSecondaryText]);
    self.bodyLabel.textAlignment = NSTextAlignmentCenter;
    self.bodyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    // Always room for two lines, so the page does not jump as the text changes.
    UIView *bodyBox = [UIView new];
    [bodyBox addSubview:self.bodyLabel];
    self.bodyLabelHeight = [bodyBox.heightAnchor constraintGreaterThanOrEqualToConstant:0.0];

    self.pageHost = [UIView new];
    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[ titleBox, self.countdownLabel, self.line, bodyBox, self.pageHost ]];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 4.0;
    [content setCustomSpacing:14.0 afterView:self.countdownLabel];
    [content setCustomSpacing:16.0 afterView:self.line];
    [content setCustomSpacing:24.0 afterView:bodyBox];
    content.translatesAutoresizingMaskIntoConstraints = NO;

    self.scrollView = [UIScrollView new];
    self.scrollView.delegate = self;
    self.scrollView.showsVerticalScrollIndicator = NO;
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:content];
    [self.view addSubview:self.scrollView];
    self.separator = [UIView new];
    self.separator.backgroundColor = [SPKUtils SPKColor_InstagramSeparator];
    self.separator.alpha = 0.0;
    self.separator.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.separator];

    __weak typeof(self) weakSelf = self;
    self.slider = [[SPKSlideControl alloc] initWithFrame:CGRectZero];
    self.slider.text = SPKL(@"REELS_SCROLL_LOCK_SLIDE_TITLE");
    [self.slider setIcon:[SPKAssetUtils instagramIconNamed:@"unlock_filled" pointSize:24.0]
           completedIcon:[SPKAssetUtils instagramIconNamed:@"lock_filled" pointSize:24.0]];
    self.slider.onProgress = ^(__unused CGFloat progress, BOOL animated) {
        // Put back while hidden, the line is left for the page change to animate.
        if (weakSelf.slider.alpha > 0.0)
            [weakSelf updateLineAnimated:animated];
    };
    self.slider.onComplete = ^{ [weakSelf slidToLock]; };
    self.keepButton = [[SPKGlassButton alloc] initWithFrame:CGRectZero];
    [self.keepButton setText:SPKL(@"REELS_SCROLL_LOCK_CANCEL_TURN_OFF_TITLE")];
    [self.keepButton addTarget:self action:@selector(keepLockedTapped) forControlEvents:UIControlEventTouchUpInside];
    self.bar = [UIView new];
    self.bar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.bar];
    for (UIView *view in @[ self.slider, self.keepButton ]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        view.alpha = 0.0;
        [self.bar addSubview:view];
        [NSLayoutConstraint activateConstraints:@[
            [view.leadingAnchor constraintEqualToAnchor:self.bar.leadingAnchor],
            [view.trailingAnchor constraintEqualToAnchor:self.bar.trailingAnchor],
            [view.bottomAnchor constraintEqualToAnchor:self.bar.bottomAnchor],
        ]];
    }

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    // Stops at a readable width on a wide screen.
    UILayoutGuide *column = [UILayoutGuide new];
    [self.view addLayoutGuide:column];
    NSLayoutConstraint *fill = [column.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-2.0 * kSPKLockPageMargin];
    fill.priority = UILayoutPriorityRequired - 1;
    UILayoutGuide *scrolled = self.scrollView.contentLayoutGuide;
    self.scrollAboveButton = [self.scrollView.bottomAnchor constraintEqualToAnchor:self.bar.topAnchor constant:-12.0];
    self.scrollToBottom = [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[
        fill,
        [column.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-2.0 * kSPKLockPageMargin],
        [column.widthAnchor constraintLessThanOrEqualToConstant:520.0],
        [column.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [column.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [column.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],

        self.bodyLabelHeight,
        [self.bodyLabel.topAnchor constraintEqualToAnchor:bodyBox.topAnchor],
        [self.bodyLabel.leadingAnchor constraintEqualToAnchor:bodyBox.leadingAnchor],
        [self.bodyLabel.trailingAnchor constraintEqualToAnchor:bodyBox.trailingAnchor],
        [self.bodyLabel.bottomAnchor constraintLessThanOrEqualToAnchor:bodyBox.bottomAnchor],

        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.separator.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.separator.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.separator.bottomAnchor constraintEqualToAnchor:self.bar.topAnchor constant:-12.0],
        [self.separator.heightAnchor constraintEqualToConstant:1.0 / UIScreen.mainScreen.scale],
        [content.topAnchor constraintEqualToAnchor:scrolled.topAnchor constant:12.0],
        [content.bottomAnchor constraintEqualToAnchor:scrolled.bottomAnchor constant:-8.0],
        [content.leadingAnchor constraintEqualToAnchor:column.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:column.trailingAnchor],
        [scrolled.widthAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.widthAnchor],

        [self.bar.heightAnchor constraintEqualToConstant:56.0],
        [self.slider.heightAnchor constraintEqualToAnchor:self.bar.heightAnchor],
        [self.keepButton.heightAnchor constraintEqualToConstant:50.0],
        [self.bar.leadingAnchor constraintEqualToAnchor:column.leadingAnchor],
        [self.bar.trailingAnchor constraintEqualToAnchor:column.trailingAnchor],
        [self.bar.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-10.0],
    ]];

    self.choosing = !self.lock.isLocked;
    [self resetChoices];
    [self rebuildAnimated:NO];
}

- (void)setUpTrailingItems {
    UIBarButtonItem *info = SPKMediaChromeTopBarButtonItemWithTint(@"info", self, @selector(infoTapped), nil, SPKL(@"REELS_SCROLL_LOCK_LIMITS_TITLE"));
#if SPK_DEV
    // Always there, so a record that can no longer be read can be cleared too.
    UIBarButtonItem *clear = SPKMediaChromeTopBarButtonItemWithTint(@"trash", self, @selector(devClearTapped), [SPKUtils SPKColor_InstagramDestructive], @"Clear Lock (dev)");
    SPKMediaChromeSetTrailingTopBarItemGroups(self.navigationItem, @[ @[ clear ], @[ info ] ]);
#else
    SPKMediaChromeSetTrailingTopBarItems(self.navigationItem, @[ info ]);
#endif
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat twoLines = ceil(self.bodyLabel.font.lineHeight * 2.0);
    if (fabs(self.bodyLabelHeight.constant - twoLines) > 0.5)
        self.bodyLabelHeight.constant = twoLines;
    [self updateSeparator];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [self updateSeparator];
}

- (void)updateSeparator {
    UIScrollView *scroll = self.scrollView;
    BOOL more = scroll.contentSize.height - CGRectGetMaxY(scroll.bounds) > 9.0;
    self.separator.alpha = more && self.scrollAboveButton.active ? 1.0 : 0.0;
}

/// Changes the lock and the title beside it as one.
- (void)showHeadline:(NSString *)text {
    BOOL locked = self.lock.isLocked;
    if ([self.headline isEqualToString:text] && self.headlineLocked == locked)
        return;
    self.headline = text;
    self.headlineLocked = locked;
    void (^change)(void) = ^{
        self.titleLabel.text = self.headline;
        self.titleGlyph.image = self.headlineLocked ? [SPKAssetUtils instagramIconNamed:@"lock_filled" pointSize:20.0]
                                                    : [SPKAssetUtils instagramIconNamed:@"unlock_filled" pointSize:20.0];
        self.titleGlyph.tintColor = self.headlineLocked ? [SPKUtils SPKColor_InstagramBlue] : [SPKUtils SPKColor_InstagramSecondaryText];
        if (self.titleRow.window)
            [self.scrollView layoutIfNeeded];
    };
    if (self.titleRow.window)
        SPKLockSwapContents(self.titleRow, change);
    else
        [UIView performWithoutAnimation:change];
}

/// Changes the text under the line in place, without the label sliding to its new size.
- (void)showBody:(NSString *)text fades:(BOOL)fades {
    // Holds the latest text, which a label halfway through a fade does not show yet.
    if ([self.bodyLabel.accessibilityLabel isEqualToString:text])
        return;
    self.bodyLabel.accessibilityLabel = text;
    void (^change)(void) = ^{
        self.bodyLabel.text = self.bodyLabel.accessibilityLabel;
        if (self.bodyLabel.window)
            [self.scrollView layoutIfNeeded];
    };
    if (fades && self.bodyLabel.window)
        SPKLockSwapContents(self.bodyLabel, change);
    else
        [UIView performWithoutAnimation:change];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    __weak typeof(self) weakSelf = self;
    [self.timer invalidate];
    // Faster than the seconds it shows, so none is skipped or held for two.
    __block NSUInteger fires = 0;
    self.timer = [NSTimer timerWithTimeInterval:0.25
                                        repeats:YES
                                          block:^(__unused NSTimer *timer) {
                                              if (++fires % 4 == 0)
                                                  [weakSelf tick];
                                              else
                                                  [weakSelf updateCountdown];
                                          }];
    [NSRunLoop.mainRunLoop addTimer:self.timer forMode:NSRunLoopCommonModes];
    [self tick];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)resetChoices {
    self.length = self.lock.isLocked ? SPKLockLengthNone : SPKLockLengthWeek;
    self.customDays = 14;
    self.customHours = 0;
    self.wantsPasscode = self.lock.needsPasscode;
    self.wantsDelay = self.lock.delaysTurnOff;
}

- (UIStackView *)cardWithRows:(NSArray<UIView *> *)rows {
    UIStackView *card = [[UIStackView alloc] initWithArrangedSubviews:rows];
    card.axis = UILayoutConstraintAxisVertical;
    card.layoutMargins = UIEdgeInsetsMake(0.0, kSPKLockCardMargin, 0.0, kSPKLockCardMargin);
    card.layoutMarginsRelativeArrangement = YES;
    card.backgroundColor = [SPKUtils SPKColor_InstagramSecondaryBackground];
    card.layer.cornerRadius = SPKLockUsesRoundedLists() ? 26.0 : 10.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    for (NSUInteger index = 0; index + 1 < rows.count; index++) {
        if ([rows[index + 1] isKindOfClass:[UIPickerView class]])
            continue;
        UIView *line = [UIView new];
        line.backgroundColor = [SPKUtils SPKColor_InstagramSeparator];
        line.translatesAutoresizingMaskIntoConstraints = NO;
        [rows[index] addSubview:line];
        [NSLayoutConstraint activateConstraints:@[
            [line.leadingAnchor constraintEqualToAnchor:rows[index].leadingAnchor constant:kSPKLockIconSize + kSPKLockIconSpacing],
            [line.trailingAnchor constraintEqualToAnchor:rows[index].trailingAnchor],
            [line.bottomAnchor constraintEqualToAnchor:rows[index].bottomAnchor],
            [line.heightAnchor constraintEqualToConstant:SPKLockUsesRoundedLists() ? 1.0 : 1.0 / UIScreen.mainScreen.scale],
        ]];
    }
    return card;
}

- (UIView *)rowWithIcon:(UIView *)icon title:(NSString *)title detail:(nullable UILabel *)detail trailing:(nullable UIView *)trailing {
    UILabel *titleLabel = SPKLockLabel(title, SPKFontStyleBody, UIFontWeightRegular, [SPKUtils SPKColor_InstagramPrimaryText]);
    UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:detail ? @[ titleLabel, detail ] : @[ titleLabel ]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.spacing = 4.0;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:trailing ? @[ icon, texts, trailing ] : @[ icon, texts ]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = kSPKLockIconSpacing;
    CGFloat padding = SPKLockUsesRoundedLists() ? 15.0 : 11.0;
    row.layoutMargins = UIEdgeInsetsMake(padding, 0.0, padding, 0.0);
    row.layoutMarginsRelativeArrangement = YES;
    [row.heightAnchor constraintGreaterThanOrEqualToConstant:SPKLockUsesRoundedLists() ? 55.0 : 46.0].active = YES;
    [trailing setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [trailing setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    if (!trailing) {
        row.isAccessibilityElement = YES;
        row.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", title, detail.text ?: @""];
    }
    return row;
}

- (UILabel *)detailLabel:(NSString *)text {
    return SPKLockLabel(text, SPKFontStyleSubheadline, UIFontWeightRegular, [SPKUtils SPKColor_InstagramSecondaryText]);
}

- (UIView *)insetLabel:(UILabel *)label {
    UIStackView *box = [[UIStackView alloc] initWithArrangedSubviews:@[ label ]];
    box.layoutMargins = UIEdgeInsetsMake(0.0, kSPKLockCardMargin, 0.0, kSPKLockCardMargin);
    box.layoutMarginsRelativeArrangement = YES;
    return box;
}

/// A section header, starting where the rows' icons do.
- (UIView *)sectionLabel:(NSString *)text {
    UILabel *label = SPKLockLabel(text, SPKLockUsesRoundedLists() ? SPKFontStyleBody : SPKFontStyleFootnote,
                                  SPKLockUsesRoundedLists() ? UIFontWeightSemibold : UIFontWeightRegular, [SPKUtils SPKColor_InstagramSecondaryText]);
    label.accessibilityTraits = UIAccessibilityTraitHeader;
    return [self insetLabel:label];
}

- (UIView *)footerLabel:(NSString *)text {
    return [self insetLabel:SPKLockLabel(text, SPKFontStyleFootnote, UIFontWeightRegular, [SPKUtils SPKColor_InstagramSecondaryText])];
}

/// Swaps the page under the header. The header and the button stay where they are and
/// only change their text.
- (void)rebuildAnimated:(BOOL)animated {
    UIStackView *old = self.body;
    UIStackView *page = [UIStackView new];
    page.axis = UILayoutConstraintAxisVertical;
    page.spacing = 8.0;
    page.translatesAutoresizingMaskIntoConstraints = NO;
    self.pageBottom.active = NO;
    self.body = page;
    self.lengthButton = nil;
    self.picker = nil;
    self.extrasCard = nil;
    self.waitDetail = nil;
    self.shownState = [self currentState];

    [UIView performWithoutAnimation:^{
        [self.pageHost addSubview:page];
        self.pageBottom = [page.bottomAnchor constraintEqualToAnchor:self.pageHost.bottomAnchor];
        [NSLayoutConstraint activateConstraints:@[
            [page.topAnchor constraintEqualToAnchor:self.pageHost.topAnchor],
            [page.leadingAnchor constraintEqualToAnchor:self.pageHost.leadingAnchor],
            [page.trailingAnchor constraintEqualToAnchor:self.pageHost.trailingAnchor],
            self.pageBottom,
        ]];
        if (self.choosing)
            [self buildChoices];
        else
            [self buildLocked];
    }];

    BOOL stricter = self.choosing && self.lock.isLocked;
    SPKMediaChromeSetLeadingTopBarItems(self.navigationItem, @[
        stricter ? SPKMediaChromeTopBarButtonItem(@"chevron_left", self, @selector(cancelChoosing))
                 : SPKMediaChromeTopBarButtonItem(@"xmark", self, @selector(closeTapped))
    ]);
    [self updateProgressAnimated:animated];

    if (!animated) {
        [old removeFromSuperview];
        return;
    }
    [UIView performWithoutAnimation:^{
        [self.view layoutIfNeeded];
        [self updateSeparator];
    }];
    old.userInteractionEnabled = NO;
    old.accessibilityElementsHidden = YES;
    page.alpha = 0.0;
    if (!UIAccessibilityIsReduceMotionEnabled())
        page.transform = CGAffineTransformMakeTranslation(0.0, 14.0);
    [UIView animateWithDuration:0.15
        delay:0.0
        options:UIViewAnimationOptionCurveEaseOut
        animations:^{ old.alpha = 0.0; }
        completion:^(__unused BOOL finished) { [old removeFromSuperview]; }];
    [UIView animateWithDuration:0.45
                          delay:0.12
         usingSpringWithDamping:1.0
          initialSpringVelocity:0.0
                        options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         page.alpha = 1.0;
                         page.transform = CGAffineTransformIdentity;
                         [self.scrollView setContentOffset:CGPointMake(0.0, -self.scrollView.adjustedContentInset.top) animated:NO];
                     }
                     completion:nil];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.titleLabel);
}

/// Shows `control` at the bottom of the sheet, or nothing.
- (void)showBarControl:(nullable UIView *)control {
    (control ? self.scrollToBottom : self.scrollAboveButton).active = NO;
    (control ? self.scrollAboveButton : self.scrollToBottom).active = YES;
    self.bar.userInteractionEnabled = control != nil;
    void (^changes)(void) = ^{
        for (UIView *view in self.bar.subviews) {
            view.alpha = view == control ? 1.0 : 0.0;
            view.userInteractionEnabled = view == control;
            view.accessibilityElementsHidden = view != control;
        }
    };
    if (!self.view.window) {
        changes();
        return;
    }
    // Queued, because the page is built with animations off.
    dispatch_async(dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.25
                              delay:0.0
                            options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:changes
                         completion:nil];
    });
}

#pragma mark - Choosing

- (NSString *)titleForLength:(SPKLockLength)length {
    switch (length) {
    case SPKLockLengthNone:
        return self.lock.timeRemaining > 0.0 ? SPKL(@"REELS_SCROLL_LOCK_LENGTH_KEEP_TITLE") : SPKL(@"REELS_SCROLL_LOCK_LENGTH_NONE_TITLE");
    case SPKLockLengthDay: return SPKL(@"REELS_SCROLL_LOCK_LENGTH_DAY_TITLE");
    case SPKLockLengthWeek: return SPKL(@"REELS_SCROLL_LOCK_LENGTH_WEEK_TITLE");
    case SPKLockLengthMonth: return SPKL(@"REELS_SCROLL_LOCK_LENGTH_MONTH_TITLE");
    case SPKLockLengthCustom: return SPKL(@"REELS_SCROLL_LOCK_LENGTH_CUSTOM_TITLE");
    default: return SPKL(@"REELS_SCROLL_LOCK_PERMANENT_TITLE");
    }
}

- (NSTimeInterval)durationForLength:(SPKLockLength)length {
    switch (length) {
    case SPKLockLengthDay: return kSPKDay;
    case SPKLockLengthWeek: return 7.0 * kSPKDay;
    case SPKLockLengthMonth: return 30.0 * kSPKDay;
    case SPKLockLengthCustom: return MIN(self.customDays * kSPKDay + self.customHours * kSPKHour, kSPKMaxCustomDays * kSPKDay);
    default: return 0.0;
    }
}

- (void)buildChoices {
    BOOL stricter = self.lock.isLocked;
    [self showHeadline:stricter ? SPKL(@"REELS_SCROLL_LOCK_STRICTER_TITLE") : SPKL(@"REELS_SCROLL_LOCK_TITLE")];

    UIButtonConfiguration *value = [UIButtonConfiguration plainButtonConfiguration];
    value.contentInsets = NSDirectionalEdgeInsetsMake(0.0, 8.0, 0.0, 0.0);
    value.image = [[UIImage systemImageNamed:@"chevron.up.chevron.down"] imageWithTintColor:[SPKUtils SPKColor_InstagramSecondaryText]
                                                                              renderingMode:UIImageRenderingModeAlwaysOriginal];
    value.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIImageSymbolWeightBold];
    value.imagePlacement = NSDirectionalRectEdgeTrailing;
    value.imagePadding = 6.0;
    value.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *incoming) {
        NSMutableDictionary *attributes = [incoming mutableCopy];
        attributes[NSFontAttributeName] = [SPKFont fontForStyle:SPKFontStyleBody weight:UIFontWeightMedium];
        return attributes;
    };
    self.lengthButton = [SPKLockLengthButton buttonWithType:UIButtonTypeSystem];
    self.lengthButton.configuration = value;
    self.lengthButton.showsMenuAsPrimaryAction = YES;
    self.lengthButton.accessibilityLabel = SPKL(@"REELS_SCROLL_LOCK_LENGTH_TITLE");
    UIView *lengthRow = [self rowWithIcon:SPKLockIcon(@"calendar", 24.0, [SPKUtils SPKColor_InstagramPrimaryText])
                                    title:SPKL(@"REELS_SCROLL_LOCK_LENGTH_TITLE")
                                   detail:nil
                                 trailing:self.lengthButton];

    self.picker = [UIPickerView new];
    self.picker.dataSource = self;
    self.picker.delegate = self;
    // Gives way while the stack view collapses it.
    NSLayoutConstraint *pickerHeight = [self.picker.heightAnchor constraintEqualToConstant:140.0];
    pickerHeight.priority = UILayoutPriorityRequired - 1;
    pickerHeight.active = YES;
    [self.picker selectRow:self.customDays inComponent:0 animated:NO];
    [self.picker selectRow:self.customHours inComponent:1 animated:NO];
    UIStackView *lengthCard = [self cardWithRows:@[ lengthRow, self.picker ]];
    lengthCard.clipsToBounds = YES;
    [self.body addArrangedSubview:lengthCard];
    [self.body setCustomSpacing:24.0 afterView:lengthCard];
    [self showLength];

    [self.body addArrangedSubview:[self sectionLabel:SPKL(@"REELS_SCROLL_LOCK_EXTRAS_HEADER")]];
    self.extrasCard = [self cardWithRows:@[
        [self switchRowWithIcon:@"key"
                          title:SPKL(@"REELS_SCROLL_LOCK_PASSCODE_TITLE")
                         detail:SPKL(@"REELS_SCROLL_LOCK_PASSCODE_HELP")
                             on:self.wantsPasscode
                         locked:self.lock.needsPasscode
                         action:@selector(passcodeChanged:)],
        [self switchRowWithIcon:@"clock"
                          title:SPKL(@"REELS_SCROLL_LOCK_DELAYED_OFF_TITLE")
                         detail:SPKL(@"REELS_SCROLL_LOCK_DELAYED_OFF_HELP")
                             on:self.wantsDelay
                         locked:self.lock.delaysTurnOff
                         action:@selector(delayChanged:)],
    ]];
    [self.body addArrangedSubview:self.extrasCard];

    [self.slider resetAnimated:self.slider.alpha > 0.0];
    [self showBarControl:self.slider];
    [self showChoiceSummaryFading:YES];
    [self refreshChoices];
}

/// Red while Permanent is picked, the one choice without a way back.
- (UIColor *)choiceColor {
    return self.length == SPKLockLengthPermanent ? [SPKUtils SPKColor_InstagramDestructive] : [SPKUtils SPKColor_InstagramPrimaryText];
}

/// Shows the chosen length on its row. Not part of the regular refresh, which would
/// replace the menu while it is open.
- (void)showLength {
    NSArray<NSArray<NSNumber *> *> *groups = @[
        @[ @(SPKLockLengthNone) ],
        @[ @(SPKLockLengthDay), @(SPKLockLengthWeek), @(SPKLockLengthMonth), @(SPKLockLengthCustom) ],
        @[ @(SPKLockLengthPermanent) ],
    ];
    __weak typeof(self) weakSelf = self;
    NSMutableArray<UIMenuElement *> *sections = [NSMutableArray array];
    for (NSArray<NSNumber *> *group in groups) {
        NSMutableArray<UIMenuElement *> *actions = [NSMutableArray array];
        for (NSNumber *number in group) {
            SPKLockLength length = number.integerValue;
            UIAction *action = [UIAction actionWithTitle:[self titleForLength:length]
                                                   image:nil
                                              identifier:nil
                                                 handler:^(__unused UIAction *sender) { [weakSelf chooseLength:length]; }];
            action.state = length == self.length ? UIMenuElementStateOn : UIMenuElementStateOff;
            // A running lock can be extended, never shortened.
            if (length <= SPKLockLengthMonth && [self durationForLength:length] <= self.lock.timeRemaining + kSPKHour)
                action.attributes = UIMenuElementAttributesDisabled;
            if (length == SPKLockLengthPermanent)
                action.attributes = UIMenuElementAttributesDestructive;
            [actions addObject:action];
        }
        [sections addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:actions]];
    }
    NSString *title = [self titleForLength:self.length];
    [UIView performWithoutAnimation:^{
        self.lengthButton.menu = [UIMenu menuWithChildren:sections];
        UIButtonConfiguration *value = self.lengthButton.configuration;
        value.title = title;
        value.baseForegroundColor = [self choiceColor];
        self.lengthButton.configuration = value;
        self.lengthButton.accessibilityValue = title;
        if (self.lengthButton.window)
            [self.scrollView layoutIfNeeded];
    }];
}

- (UIView *)switchRowWithIcon:(NSString *)icon title:(NSString *)title detail:(NSString *)detail on:(BOOL)on locked:(BOOL)locked action:(SEL)action {
    SPKSwitch *control = [SPKSwitch new];
    control.on = on;
    control.enabled = !locked;
    control.accessibilityLabel = title;
    control.accessibilityHint = detail;
    [control addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    return [self rowWithIcon:SPKLockIcon(icon, 24.0, [SPKUtils SPKColor_InstagramPrimaryText]) title:title detail:[self detailLabel:detail] trailing:control];
}

- (BOOL)choiceIsStricter {
    if (self.length == SPKLockLengthPermanent)
        return YES;
    if (self.length != SPKLockLengthNone)
        return [self durationForLength:self.length] > self.lock.timeRemaining;
    return (self.wantsPasscode && !self.lock.needsPasscode) || (self.wantsDelay && !self.lock.delaysTurnOff);
}

- (void)showChoiceSummaryFading:(BOOL)fades {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    if (self.length == SPKLockLengthPermanent) {
        [lines addObject:SPKL(@"REELS_SCROLL_LOCK_PERMANENT_HELP")];
    } else {
        NSTimeInterval wait = MAX([self durationForLength:self.length], self.lock.timeRemaining);
        BOOL extras = self.wantsPasscode || self.wantsDelay;
        if (wait > 0.0)
            [lines addObject:[NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_UNTIL_FORMAT"), [self dateAfter:wait]]];
        if (wait > 0.0 && !extras)
            [lines addObject:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_STAYS_ON")];
        // With a timer the switches below already say this.
        if (self.wantsPasscode && wait <= 0.0)
            [lines addObject:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_PASSCODE")];
        if (self.wantsDelay && wait <= 0.0)
            [lines addObject:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_DELAY")];
        if (!lines.count)
            [lines addObject:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_NOTHING")];
    }
    [self showBody:[lines componentsJoinedByString:@"\n"] fades:fades];
}

- (void)refreshChoices {
    // First: it settles the layout, which would swallow the changes animated below.
    [self showChoiceSummaryFading:NO];
    [self updateCountdown];
    BOOL permanent = self.length == SPKLockLengthPermanent;
    self.picker.hidden = self.length != SPKLockLengthCustom;
    self.picker.alpha = self.picker.hidden ? 0.0 : 1.0;
    // Nothing else matters once there is no way to turn it off.
    self.extrasCard.alpha = permanent ? 0.35 : 1.0;
    self.extrasCard.userInteractionEnabled = !permanent;
    self.extrasCard.accessibilityElementsHidden = permanent;
    self.slider.enabled = [self choiceIsStricter];
    self.slider.color = permanent ? [SPKUtils SPKColor_InstagramDestructive] : [SPKUtils SPKColor_InstagramBlue];
}

- (void)refreshChoicesAnimated {
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [UIView animateWithDuration:0.35
                          delay:0.0
         usingSpringWithDamping:0.9
          initialSpringVelocity:0.0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         [self refreshChoices];
                         [self.view layoutIfNeeded];
                         [self updateSeparator];
                     }
                     completion:nil];
}

- (void)chooseLength:(SPKLockLength)length {
    if (self.length == length)
        return;
    self.length = length;
    [self showLength];
    [self refreshChoicesAnimated];
}

- (void)passcodeChanged:(UISwitch *)sender {
    self.wantsPasscode = sender.isOn;
    [self refreshChoicesAnimated];
}

- (void)delayChanged:(UISwitch *)sender {
    self.wantsDelay = sender.isOn;
    [self refreshChoicesAnimated];
}

- (void)cancelChoosing {
    self.choosing = NO;
    [self rebuildAnimated:YES];
}

- (NSInteger)numberOfComponentsInPickerView:(UIPickerView *)pickerView {
    return 2;
}

- (NSInteger)pickerView:(UIPickerView *)pickerView numberOfRowsInComponent:(NSInteger)component {
    return component == 0 ? kSPKMaxCustomDays + 1 : 24;
}

- (NSString *)pickerView:(UIPickerView *)pickerView titleForRow:(NSInteger)row forComponent:(NSInteger)component {
    return component == 0 ? SPKLP(@"REELS_SCROLL_LOCK_LENGTH_DAYS_COUNT", row) : SPKLP(@"REELS_SCROLL_LOCK_LENGTH_HOURS_COUNT", row);
}

- (void)pickerView:(UIPickerView *)pickerView didSelectRow:(NSInteger)row inComponent:(NSInteger)component {
    if (component == 0)
        self.customDays = row;
    else
        self.customHours = row;
    [self refreshChoices];
}

#pragma mark - Locked

- (void)buildLocked {
    SPKReelsScrollLockManager *lock = self.lock;
    BOOL waiting = lock.timeRemaining > 0.0;
    BOOL extras = lock.needsPasscode || lock.delaysTurnOff;

    NSString *title = SPKL(@"REELS_SCROLL_LOCK_STATE_LOCKED_TITLE");
    NSString *body = SPKL(@"REELS_SCROLL_LOCK_STATE_LOCKED_BODY");
    if (lock.isPermanent) {
        title = SPKL(@"REELS_SCROLL_LOCK_STATE_PERMANENT_TITLE");
        body = SPKL(@"REELS_SCROLL_LOCK_PERMANENT_HELP");
    } else if (lock.isTurningOff) {
        title = SPKL(@"REELS_SCROLL_LOCK_STATE_TURNING_OFF_TITLE");
        body = [NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_STATE_TURNING_OFF_BODY_FORMAT"), [self dateAfter:lock.turnOffRemaining]];
    } else if (waiting) {
        body = [NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_SUMMARY_UNTIL_FORMAT"), [self dateAfter:lock.timeRemaining]];
        if (!extras)
            body = [NSString stringWithFormat:@"%@\n%@", body, SPKL(@"REELS_SCROLL_LOCK_SUMMARY_STAYS_ON")];
    }
    [self showHeadline:title];
    [self showBody:body fades:YES];

    // A timer alone needs no list: the countdown above says it all.
    if (extras && !lock.isPermanent) {
        NSMutableArray<UIView *> *steps = [NSMutableArray array];
        if (waiting || lock.hadTimer) {
            UILabel *detail = [self detailLabel:nil];
            if (waiting)
                self.waitDetail = detail;
            [steps addObject:[self stepWithIcon:@"clock" title:SPKL(@"REELS_SCROLL_LOCK_STEP_TIMER_TITLE") detail:detail done:!waiting]];
        }
        if (lock.needsPasscode)
            [steps addObject:[self stepWithIcon:@"key"
                                          title:SPKL(@"REELS_SCROLL_LOCK_STEP_PASSCODE_TITLE")
                                         detail:[self detailLabel:SPKL(@"REELS_SCROLL_LOCK_STEP_PASSCODE_DETAIL")]
                                           done:lock.isTurningOff]];
        if (lock.delaysTurnOff) {
            UILabel *detail = [self detailLabel:SPKL(@"REELS_SCROLL_LOCK_STEP_DELAY_DETAIL")];
            if (lock.isTurningOff)
                self.waitDetail = detail;
            [steps addObject:[self stepWithIcon:@"clock" title:SPKL(@"REELS_SCROLL_LOCK_STEP_DELAY_TITLE") detail:detail done:NO]];
        }
        [self.body addArrangedSubview:[self sectionLabel:SPKL(@"REELS_SCROLL_LOCK_STEPS_HEADER")]];
        [self.body addArrangedSubview:[self cardWithRows:steps]];
    }

    NSMutableArray<UIView *> *actions = [NSMutableArray array];
    if (!lock.isPermanent)
        [actions addObject:[self actionWithIcon:@"lock" title:SPKL(@"REELS_SCROLL_LOCK_STRICTER_TITLE") opensPage:YES action:@selector(stricterTapped)]];
    // The way out is there, but never the button that stands out.
    if (lock.canTurnOff)
        [actions addObject:[self actionWithIcon:@"unlock" title:SPKL(@"REELS_SCROLL_LOCK_TURN_OFF_TITLE") opensPage:NO action:@selector(turnOffTapped)]];
    if (actions.count)
        [self addGroup:[self cardWithRows:actions]];
    // On its own, because it goes away once the page is left.
    if (lock.hasPendingChanges) {
        [self addGroup:[self cardWithRows:@[ [self actionWithIcon:@"undo"
                                                            title:SPKL(@"REELS_SCROLL_LOCK_UNDO_ACTION")
                                                        opensPage:NO
                                                           action:@selector(undoTapped)] ]]];
        [self.body addArrangedSubview:[self footerLabel:SPKL(@"REELS_SCROLL_LOCK_UNDO_FOOTER")]];
    }

    [self showBarControl:lock.isTurningOff ? self.keepButton : nil];
}

/// Adds a card with the gap that separates two groups of a list.
- (void)addGroup:(UIView *)card {
    UIView *previous = self.body.arrangedSubviews.lastObject;
    if (previous)
        [self.body setCustomSpacing:24.0 afterView:previous];
    [self.body addArrangedSubview:card];
}

- (UIView *)actionWithIcon:(NSString *)icon title:(NSString *)title opensPage:(BOOL)opensPage action:(SEL)action {
    UIView *row = [self rowWithIcon:SPKLockIcon(icon, 24.0, [SPKUtils SPKColor_InstagramPrimaryText])
                              title:title
                             detail:nil
                           trailing:opensPage ? SPKLockIcon(@"chevron_right", 12.0, [SPKUtils SPKColor_InstagramTertiaryText]) : nil];
    row.userInteractionEnabled = NO;
    row.isAccessibilityElement = NO;
    row.accessibilityElementsHidden = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    SPKLockActionRow *control = [SPKLockActionRow new];
    control.isAccessibilityElement = YES;
    control.accessibilityLabel = title;
    control.accessibilityTraits = UIAccessibilityTraitButton;
    [control addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [control addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [control.heightAnchor constraintGreaterThanOrEqualToConstant:44.0],
        [row.topAnchor constraintEqualToAnchor:control.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:control.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:control.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:control.trailingAnchor],
    ]];
    return control;
}

- (UIView *)stepWithIcon:(NSString *)icon title:(NSString *)title detail:(UILabel *)detail done:(BOOL)done {
    if (done)
        detail.text = SPKL(@"REELS_SCROLL_LOCK_STEP_DONE_DETAIL");
    UIImageView *image = SPKLockIcon(done ? @"circle_check_filled" : icon, 24.0,
                                     done ? [SPKUtils SPKColor_InstagramSuccess] : [SPKUtils SPKColor_InstagramPrimaryText]);
    return [self rowWithIcon:image title:title detail:detail trailing:nil];
}

- (void)stricterTapped {
    [self resetChoices];
    self.choosing = YES;
    [self rebuildAnimated:YES];
}

#pragma mark - Time

- (NSString *)dateAfter:(NSTimeInterval)interval {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:[SPKStrings activeLanguage]];
    BOOL farAway = interval > 300.0 * kSPKDay;
    [formatter setLocalizedDateFormatFromTemplate:farAway ? @"dMMMMy" : @"EEEdMMMjmm"];
    return [formatter stringFromDate:[NSDate dateWithTimeIntervalSinceNow:interval]];
}

/// Everything that changes which rows and buttons the page has.
- (NSString *)currentState {
    SPKReelsScrollLockManager *lock = self.lock;
    return [NSString stringWithFormat:@"%d%d%d%d%d", self.choosing, lock.isLocked, lock.isTurningOff, lock.canTurnOff, lock.hasPendingChanges];
}

/// The time left, or what stands in for it when nothing is counting down.
- (void)updateCountdown {
    SPKReelsScrollLockManager *lock = self.lock;
    NSTimeInterval left = lock.isTurningOff ? lock.turnOffRemaining : lock.timeRemaining;
    BOOL permanent = lock.isPermanent;
    BOOL passcode = lock.needsPasscode;
    BOOL delay = lock.delaysTurnOff;
    if (self.choosing) {
        left = MAX([self durationForLength:self.length], lock.timeRemaining);
        permanent = self.length == SPKLockLengthPermanent;
        passcode = self.wantsPasscode;
        delay = self.wantsDelay;
    }

    NSString *text = nil;
    if (permanent) {
        text = SPKL(@"REELS_SCROLL_LOCK_PERMANENT_TITLE");
    } else if (left > 0.0) {
        NSTimeInterval seconds = ceil(left);
        NSCalendarUnit units = NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond;
        self.countdownFormatter.allowedUnits = seconds > kSPKDay ? units | NSCalendarUnitDay : units;
        text = [self.countdownFormatter stringFromTimeInterval:seconds];
    } else if (passcode) {
        text = SPKL(@"REELS_SCROLL_LOCK_PASSCODE_TITLE");
    } else if (delay) {
        text = SPKL(@"REELS_SCROLL_LOCK_DELAYED_OFF_TITLE");
    } else {
        text = SPKL(@"REELS_SCROLL_LOCK_LENGTH_NONE_TITLE");
    }
    if (![self.countdownLabel.text isEqualToString:text])
        self.countdownLabel.text = text;
    self.countdownLabel.textColor = self.choosing ? [self choiceColor] : [SPKUtils SPKColor_InstagramPrimaryText];
}

/// Follows the slide before there is a lock, and the time left after.
- (void)updateLineAnimated:(BOOL)animated {
    SPKReelsScrollLockManager *lock = self.lock;
    NSTimeInterval left = lock.isTurningOff ? lock.turnOffRemaining : lock.timeRemaining;
    BOOL counting = !lock.isPermanent && left > 0.0;
    self.line.fill.backgroundColor = self.choosing && !lock.isLocked ? self.slider.color : [SPKUtils SPKColor_InstagramBlue];
    [self.line setFraction:!lock.isLocked ? self.slider.progress : counting ? lock.waitProgress : 1.0 animated:animated];
}

- (void)updateProgressAnimated:(BOOL)animated {
    [self updateCountdown];
    SPKReelsScrollLockManager *lock = self.lock;
    NSTimeInterval left = lock.isTurningOff ? lock.turnOffRemaining : lock.timeRemaining;
    BOOL counting = lock.isLocked && !lock.isPermanent && left > 0.0;
    [self updateLineAnimated:animated];
    if (counting && self.waitDetail) {
        NSString *time = [SPKReelsScrollLockManager textForInterval:left];
        self.waitDetail.text = [NSString stringWithFormat:SPKL(@"REELS_SCROLL_LOCK_STATUS_TIME_LEFT_FORMAT"), time];
        UIView *row = self.waitDetail.superview.superview;
        UILabel *title = (UILabel *)((UIStackView *)self.waitDetail.superview).arrangedSubviews.firstObject;
        row.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", title.text ?: @"", self.waitDetail.text];
    }
}

- (void)tick {
    if (!self.choosing && !self.lock.isLocked) {
        // It ended while the sheet was open.
        self.choosing = YES;
        [self resetChoices];
    }
    if (![[self currentState] isEqualToString:self.shownState]) {
        [self rebuildAnimated:YES];
        return;
    }
    if (self.choosing)
        [self refreshChoices];
    [self updateProgressAnimated:NO];
}

#pragma mark - Actions

- (void)slidToLock {
    if (self.length == SPKLockLengthPermanent)
        [self confirmPermanent];
    else if (self.wantsPasscode && !self.lock.needsPasscode)
        [self choosePasscode];
    else
        [self applyChoices];
}

- (void)keepLockedTapped {
    [self finishChange:[self.lock cancelTurnOff]];
}

- (void)confirmPermanent {
    __weak typeof(self) weakSelf = self;
    [SPKIGAlertPresenter presentAlertFromViewController:self
                                                  title:SPKL(@"REELS_SCROLL_LOCK_PERMANENT_CONFIRM_TITLE")
                                                message:SPKL(@"REELS_SCROLL_LOCK_PERMANENT_CONFIRM_MESSAGE")
                                                actions:@[
                                                    [SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_CANCEL")
                                                                                style:SPKIGAlertActionStyleCancel
                                                                              handler:^{ [weakSelf.slider resetAnimated:YES]; }],
                                                    [SPKIGAlertAction actionWithTitle:SPKL(@"REELS_SCROLL_LOCK_CONFIRM_ACTION")
                                                                                style:SPKIGAlertActionStyleDestructive
                                                                              handler:^{
                                                                                  [weakSelf finishChange:[weakSelf.lock lockPermanently]];
                                                                              }],
                                                ]];
}

- (void)choosePasscode {
    __weak typeof(self) weakSelf = self;
    [SPKGalleryLockViewController presentMode:SPKGalleryLockModeSetPasscode
                                   forManager:self.lock
                           fromViewController:self
                                   completion:^(BOOL success) {
                                       if (success)
                                           [weakSelf applyChoices];
                                       else
                                           [weakSelf.slider resetAnimated:YES];
                                   }];
}

- (void)applyChoices {
    SPKReelsScrollLockManager *lock = self.lock;
    BOOL saved = YES;
    // First, because the passcode is already stored and is removed again on failure.
    if (self.wantsPasscode && !lock.needsPasscode)
        saved = [lock requirePasscode];
    if (saved && self.wantsDelay && !lock.delaysTurnOff)
        saved = [lock delayTurningOff];
    NSTimeInterval duration = [self durationForLength:self.length];
    if (saved && duration > lock.timeRemaining)
        saved = [lock lockForDuration:duration];
    [self finishChange:saved];
}

- (void)finishChange:(BOOL)saved {
    if (saved)
        [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
    self.choosing = !self.lock.isLocked;
    if (self.choosing)
        [self resetChoices];
    [self rebuildAnimated:YES];
    if (saved)
        return;
    [SPKIGAlertPresenter presentAlertFromViewController:self
                                                  title:SPKL(@"REELS_SCROLL_LOCK_SAVE_FAILED_TITLE")
                                                message:SPKL(@"REELS_SCROLL_LOCK_SAVE_FAILED_MESSAGE")
                                                actions:@[ [SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_OK")
                                                                                       style:SPKIGAlertActionStyleCancel
                                                                                     handler:nil] ]];
}

- (void)infoTapped {
    [SPKIGAlertPresenter presentAlertFromViewController:self
                                                  title:SPKL(@"REELS_SCROLL_LOCK_LIMITS_TITLE")
                                                message:SPKL(@"REELS_SCROLL_LOCK_LIMITS_MESSAGE")
                                                actions:@[ [SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_OK")
                                                                                       style:SPKIGAlertActionStyleCancel
                                                                                     handler:nil] ]];
}

- (void)undoTapped {
    [self finishChange:[self.lock undoPendingChanges]];
}

- (void)turnOffTapped {
    __weak typeof(self) weakSelf = self;
    void (^finish)(void) = ^{
        BOOL saved = [weakSelf.lock turnOff];
        if (saved && !weakSelf.lock.isLocked) {
            weakSelf.turnedOff = YES;
            [weakSelf closeTapped];
            return;
        }
        [weakSelf finishChange:saved];
    };
    if (!self.lock.needsPasscode) {
        finish();
        return;
    }
    [SPKGalleryLockViewController presentUnlockForManager:self.lock
                                       fromViewController:self
                                               completion:^(BOOL success) {
                                                   if (success)
                                                       finish();
                                               }];
}

#if SPK_DEV
- (void)devClearTapped {
    [self finishChange:[self.lock devClearLock]];
}
#endif

#pragma mark - Closing

- (void)finishClosing {
    void (^onClose)(BOOL) = self.onClose;
    self.onClose = nil;
    if (onClose)
        onClose(self.turnedOff);
}

- (void)closeTapped {
    [self.navigationController dismissViewControllerAnimated:YES
                                                  completion:^{
                                                      [self finishClosing];
                                                  }];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController {
    [self finishClosing];
}

@end
