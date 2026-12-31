#import "SPKStrings.h"
#import "SPKUpdateSheetViewController.h"
#import "SPKChangelogView.h"
#import "SPKUpdateChecker.h"
#import "SPKUpdateFeed.h"
#import "SPKUpdateDownloadPresenter.h"
#import "SPKUpdateInstallChooserView.h"
#import "SPKUpdateInstaller.h"
#import "../UI/SPKIGAlertPresenter.h"
#import "../UI/SPKBrandHeroView.h"
#import "../UI/SPKGlassButton.h"
#import "../../Utils.h"
#import "../UI/SPKFont.h"

static const CGFloat kSPKUpdateSheetTopInset = 32.0;
static const CGFloat kSPKUpdateSheetBottomInset = 10.0;
static const CGFloat kSPKUpdateSheetSideInset = 24.0;
static const CGFloat kSPKUpdateSheetHeaderToActions = 22.0;
// How far past its compact height the sheet travels before the changelog has fully replaced the
// version header. A short distance, so the swap reads as one motion with the sheet growing.
static const CGFloat kSPKUpdateSheetMorphDistance = 160.0;
static NSString *const kSPKUpdateSheetCompactDetent = @"spk.update.compact";
// The changelog ends this far above the buttons, where a hairline marks the edge.
static const CGFloat kSPKUpdateSheetActionsBarGap = 12.0;
// Swapping what the expanded sheet shows (changelog or install page) while it is already expanded.
static const NSTimeInterval kSPKUpdateSheetSwapDuration = 0.3;

@interface SPKUpdateSheetViewController () <UISheetPresentationControllerDelegate>
@property (nonatomic, strong) UIStackView *headerStack;
@property (nonatomic, strong) UIStackView *actionsStack;
@property (nonatomic, strong) SPKChangelogView *changelogView;
@property (nonatomic, strong) UIView *actionsHairline;
@property (nonatomic, strong) NSLayoutConstraint *actionsHairlineHeight;
@property (nonatomic, strong) UIImageView *swipeHintChevron;
@property (nonatomic, assign) CGFloat measuredWidth;
@property (nonatomic, assign) BOOL announce;
@property (nonatomic, assign) BOOL hasAppeared;
@property (nonatomic, strong) UIImpactFeedbackGenerator *softImpact;
@property (nonatomic, strong) UISelectionFeedbackGenerator *selectionFeedback;
/// Holds the version header, changelog and buttons; the install page sits above it.
@property (nonatomic, strong) UIView *promptPage;
@property (nonatomic, strong) SPKGlassButton *updateButton;
@property (nonatomic, copy) NSString *updateButtonText;
@property (nonatomic, strong, nullable) SPKUpdateInstallChooserView *chooserPage;
/// The signers this install is offered, and the one it used last (nil before any handoff).
@property (nonatomic, copy) NSArray<SPKUpdateSigner *> *signers;
@property (nonatomic, strong, nullable) SPKUpdateSigner *lastSigner;
/// What the expanded sheet shows: the install page after Update, the changelog otherwise.
@property (nonatomic, assign) BOOL chooserMode;
/// Set once the install page has been fully shown, so collapsing the sheet afterwards hands the
/// expanded height back to the changelog.
@property (nonatomic, assign) BOOL chooserReached;
/// Whether Update was tapped over the changelog, so Back returns to it rather than collapsing.
@property (nonatomic, assign) BOOL promptWasLarge;
@property (nonatomic, assign) BOOL handingOff;
/// Fetched on the first handoff and kept, so trying a second app does not verify the feed again.
@property (nonatomic, strong, nullable) SPKUpdateBuild *build;
#if SPK_DEV
@property (nonatomic, copy, nullable) NSString *devVariant;
@property (nonatomic, assign) BOOL devOpensChooser;
#endif
@end

@implementation SPKUpdateSheetViewController

+ (void)presentFromViewController:(nullable UIViewController *)presenter {
    [self presentFromViewController:presenter announce:NO];
}

+ (void)presentFromViewController:(nullable UIViewController *)presenter announce:(BOOL)announce {
    UIViewController *from = presenter ?: topMostController();
    if (!from || from.presentedViewController)
        return;
    SPKUpdateSheetViewController *sheet = [SPKUpdateSheetViewController new];
    sheet.announce = announce;
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    // Unprompted, a stray tap above the sheet or a downward flick would throw it away unread, so
    // only the buttons close it. A drag still moves it between its two heights. Opened from About,
    // it was asked for and dismisses normally.
    sheet.modalInPresentation = announce;
    sheet.overrideUserInterfaceStyle = from.overrideUserInterfaceStyle;
    [from presentViewController:sheet animated:YES completion:nil];
}

#if SPK_DEV
+ (void)presentInstallPageFromViewController:(nullable UIViewController *)presenter variant:(nullable NSString *)variant {
    UIViewController *from = presenter ?: topMostController();
    if (!from || from.presentedViewController)
        return;
    SPKUpdateSheetViewController *sheet = [SPKUpdateSheetViewController new];
    sheet.devVariant = variant;
    sheet.devOpensChooser = YES;
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    sheet.overrideUserInterfaceStyle = from.overrideUserInterfaceStyle;
    [from presentViewController:sheet animated:YES completion:nil];
}
#endif

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SPKUtils SPKColor_InstagramGroupedBackground];

    self.promptPage = [UIView new];
    self.promptPage.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.promptPage];
    [NSLayoutConstraint activateConstraints:@[
        [self.promptPage.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.promptPage.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.promptPage.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.promptPage.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    NSString *variant = [SPKUpdateFeed currentInstallVariant];
#if SPK_DEV
    variant = self.devVariant ?: variant;
#endif
    self.signers = [SPKUpdateSigner signersForVariant:variant];
    self.lastSigner = [SPKUpdateChecker canDownloadUpdate] ? [SPKUpdateInstaller lastUsedSignerForVariant:variant] : nil;

    NSString *latest = [SPKUpdateChecker displayVersion:[SPKUpdateChecker latestKnownVersion] ?: @""];
    NSString *installed = [SPKUpdateChecker displayVersion:[SPKUpdateChecker installedVersion]];

    // Header: what is new and what is installed. Fades out as the sheet grows into the changelog.
    SPKBrandHeroView *hero = [[SPKBrandHeroView alloc] initWithFrame:CGRectZero];
    hero.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [hero.widthAnchor constraintEqualToConstant:76.0],
        [hero.heightAnchor constraintEqualToConstant:76.0],
    ]];

    UILabel *titleLabel = [UILabel new];
    titleLabel.text = [NSString stringWithFormat:SPKL(@"UPDATE_SHEET_TITLE_FORMAT"), latest];
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleTitle2 weight:UIFontWeightBold] to:titleLabel];
    titleLabel.textColor = [SPKUtils SPKColor_InstagramPrimaryText];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.numberOfLines = 0;

    UILabel *bodyLabel = [UILabel new];
    bodyLabel.text = [NSString stringWithFormat:SPKL(@"UPDATE_SHEET_INSTALLED_FORMAT"), installed];
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleCallout] to:bodyLabel];
    bodyLabel.textColor = [SPKUtils SPKColor_InstagramSecondaryText];
    bodyLabel.textAlignment = NSTextAlignmentCenter;
    bodyLabel.numberOfLines = 0;

    UIControl *swipeHint = [self swipeHintControl];

    self.headerStack = [[UIStackView alloc] initWithArrangedSubviews:@[ hero, titleLabel, bodyLabel, swipeHint ]];
    self.headerStack.axis = UILayoutConstraintAxisVertical;
    self.headerStack.alignment = UIStackViewAlignmentCenter;
    self.headerStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.headerStack setCustomSpacing:18.0 afterView:hero];
    [self.headerStack setCustomSpacing:6.0 afterView:titleLabel];
    [self.headerStack setCustomSpacing:14.0 afterView:bodyLabel];
    [self.promptPage addSubview:self.headerStack];

    // Actions: stay pinned to the bottom in both states, so the changelog can be read and acted on.
    SPKGlassButton *updateButton = [[SPKGlassButton alloc] initWithFrame:CGRectZero];
    self.updateButton = updateButton;
    // A sideloaded build without a downloadable release is published on the Telegram channel, so
    // the button says where it goes; otherwise it updates from here.
    BOOL updatesHere = [SPKUpdateChecker isJailbreakInstall] || [SPKUpdateChecker canDownloadUpdate];
    // With a signing app used before, Update goes straight to it and says which one.
    SPKUpdateSigner *lastSigner = self.lastSigner;
    if (lastSigner)
        self.updateButtonText = [NSString stringWithFormat:SPKL(@"UPDATE_SHEET_ACTION_UPDATE_WITH_FORMAT"), lastSigner.name];
    else
        self.updateButtonText = updatesHere ? SPKL(@"UPDATE_SHEET_ACTION_UPDATE") : SPKL(@"UPDATE_SHEET_ACTION_TELEGRAM");
    [updateButton setText:self.updateButtonText];
    updateButton.translatesAutoresizingMaskIntoConstraints = NO;
    [updateButton addTarget:self action:@selector(updateTapped) forControlEvents:UIControlEventTouchUpInside];
    [updateButton.heightAnchor constraintEqualToConstant:50.0].active = YES;

    UIButton *notNowButton = [self secondaryButtonWithTitle:SPKL(@"ALERT_ACTION_NOT_NOW") action:@selector(notNowTapped)];
    UIButton *skipButton = [self secondaryButtonWithTitle:[NSString stringWithFormat:SPKL(@"UPDATE_SHEET_SKIP_VERSION_FORMAT"), latest]
                                                   action:@selector(skipTapped)];
    UIStackView *secondaryRow = [[UIStackView alloc] initWithArrangedSubviews:@[ notNowButton, skipButton ]];
    secondaryRow.axis = UILayoutConstraintAxisHorizontal;
    secondaryRow.distribution = UIStackViewDistributionFillEqually;
    secondaryRow.spacing = 12.0;
    [secondaryRow.heightAnchor constraintEqualToConstant:36.0].active = YES;

    NSMutableArray<UIView *> *actionRows = [NSMutableArray arrayWithObjects:updateButton, secondaryRow, nil];
    if (lastSigner) {
        UIButton *otherAppButton = [self secondaryButtonWithTitle:SPKL(@"UPDATE_SHEET_ACTION_OTHER_APP") action:@selector(otherAppTapped)];
        [otherAppButton.heightAnchor constraintEqualToConstant:30.0].active = YES;
        [actionRows insertObject:otherAppButton atIndex:1];
    }
    self.actionsStack = [[UIStackView alloc] initWithArrangedSubviews:actionRows];
    self.actionsStack.axis = UILayoutConstraintAxisVertical;
    self.actionsStack.spacing = 6.0;
    self.actionsStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.promptPage addSubview:self.actionsStack];

    // The changelog fills the expanded sheet down to the hairline over the buttons, opening on what
    // the update adds. Loaded as soon as the sheet is up.
    self.changelogView = [[SPKChangelogView alloc] initWithOptions:SPKChangelogOptionFoldInstalled];
    self.changelogView.translatesAutoresizingMaskIntoConstraints = NO;
    self.changelogView.alpha = 0.0;
    [self.promptPage insertSubview:self.changelogView belowSubview:self.actionsStack];

    // Marks where the changelog stops above the buttons, once it is showing.
    self.actionsHairline = [UIView new];
    self.actionsHairline.translatesAutoresizingMaskIntoConstraints = NO;
    self.actionsHairline.backgroundColor = [SPKUtils SPKColor_InstagramSeparator];
    self.actionsHairline.alpha = 0.0;
    [self.promptPage addSubview:self.actionsHairline];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.actionsStack.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-kSPKUpdateSheetBottomInset],
        [self.actionsStack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:kSPKUpdateSheetSideInset],
        [self.actionsStack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-kSPKUpdateSheetSideInset],

        // The header sits on the actions, so a taller sheet only adds space above it.
        [self.headerStack.bottomAnchor constraintEqualToAnchor:self.actionsStack.topAnchor constant:-kSPKUpdateSheetHeaderToActions],
        [self.headerStack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:kSPKUpdateSheetSideInset],
        [self.headerStack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-kSPKUpdateSheetSideInset],
        [titleLabel.widthAnchor constraintEqualToAnchor:self.headerStack.widthAnchor],
        [bodyLabel.widthAnchor constraintEqualToAnchor:self.headerStack.widthAnchor],

        [self.changelogView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.changelogView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.changelogView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        // Ends at the hairline, so the notes never run under the buttons.
        [self.changelogView.bottomAnchor constraintEqualToAnchor:self.actionsHairline.topAnchor],

        [self.actionsHairline.bottomAnchor constraintEqualToAnchor:self.actionsStack.topAnchor constant:-kSPKUpdateSheetActionsBarGap],
        [self.actionsHairline.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.actionsHairline.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
    self.actionsHairlineHeight = [self.actionsHairline.heightAnchor constraintEqualToConstant:0.5];
    self.actionsHairlineHeight.active = YES;

    self.softImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
    self.selectionFeedback = [UISelectionFeedbackGenerator new];
    // Woken here rather than in -viewWillAppear:, so the arrival tap is ready the moment the
    // sheet starts to rise.
    [self.softImpact prepare];

    // Entrance start state (see -animateEntrance). The header's own alpha belongs to the morph, so
    // the entrance fades its rows instead.
    for (UIView *row in self.headerStack.arrangedSubviews)
        row.alpha = 0.0;
    self.headerStack.transform = CGAffineTransformMakeScale(0.9, 0.9);
    self.actionsStack.alpha = 0.0;
    self.actionsStack.transform = CGAffineTransformMakeTranslation(0.0, 10.0);

    [self configureSheet];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.selectionFeedback prepare];
    if (!self.hasAppeared) {
        // A single gentle tap as the sheet starts to rise, only when it arrives unprompted. Fired
        // here because -viewDidAppear: only runs once the slide has already finished.
        if (self.announce) {
            [self.softImpact impactOccurredWithIntensity:0.65];
            [self.softImpact prepare];
        }
        // Runs with the slide rather than after it, so the sheet never rises empty.
        [self animateEntrance];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.hasAppeared)
        return;
    self.hasAppeared = YES;
#if SPK_DEV
    if (self.devOpensChooser) {
        [self.changelogView loadIfNeeded];
        [self showChooser];
        return;
    }
#endif
    [self nudgeSwipeHint];
    // Load the changelog while the version is being read, so growing the sheet reveals a page that
    // is already drawn. Only once the sheet is up, so building the web view cannot stall the slide.
    [self.changelogView loadIfNeeded];
}

/// While the sheet slides up, the header grows into place and the buttons rise in just behind it.
- (void)animateEntrance {
    void (^showHeader)(void) = ^{
        for (UIView *row in self.headerStack.arrangedSubviews)
            row.alpha = 1.0;
        self.headerStack.transform = CGAffineTransformIdentity;
    };
    void (^showActions)(void) = ^{
        self.actionsStack.alpha = 1.0;
        self.actionsStack.transform = CGAffineTransformIdentity;
    };
    if (UIAccessibilityIsReduceMotionEnabled()) {
        showHeader();
        showActions();
        return;
    }
    [UIView animateWithDuration:0.5
                          delay:0.0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.4
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:showHeader
                     completion:nil];
    [UIView animateWithDuration:0.4
                          delay:0.1
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:showActions
                     completion:nil];
}

/// The way into the changelog is dragging the sheet up, so the header says so instead of offering
/// a button. Still a control, so a tap (and VoiceOver's activate) opens it too.
- (UIControl *)swipeHintControl {
    UIControl *control = [UIControl new];
    control.isAccessibilityElement = YES;
    control.accessibilityTraits = UIAccessibilityTraitButton;
    control.accessibilityLabel = SPKL(@"UPDATE_SHEET_CHANGELOG_SWIPE_HINT");
    [control addTarget:self action:@selector(changelogTapped) forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:22.0 weight:UIImageSymbolWeightSemibold];
    UIImageView *chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.compact.up" withConfiguration:config]];
    chevron.tintColor = [SPKUtils SPKColor_InstagramSecondaryText];
    chevron.contentMode = UIViewContentModeCenter;
    self.swipeHintChevron = chevron;

    UILabel *label = [UILabel new];
    label.text = SPKL(@"UPDATE_SHEET_CHANGELOG_SWIPE_HINT");
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleFootnote weight:UIFontWeightMedium] to:label];
    label.textColor = [SPKUtils SPKColor_InstagramSecondaryText];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ chevron, label ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 0.0;
    stack.userInteractionEnabled = NO;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [control addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:control.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:control.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:control.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:control.trailingAnchor],
    ]];
    return control;
}

/// Lifts the chevron a few points twice once the sheet has settled, so the hint reads as a
/// direction to drag rather than a label.
- (void)nudgeSwipeHint {
    if (UIAccessibilityIsReduceMotionEnabled())
        return;
    UIImageView *chevron = self.swipeHintChevron;
    [UIView animateKeyframesWithDuration:1.6
                                   delay:0.3
                                 options:UIViewKeyframeAnimationOptionCalculationModeCubic | UIViewKeyframeAnimationOptionAllowUserInteraction
                              animations:^{
                                  [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.25 animations:^{
                                      chevron.transform = CGAffineTransformMakeTranslation(0.0, -5.0);
                                  }];
                                  [UIView addKeyframeWithRelativeStartTime:0.25 relativeDuration:0.25 animations:^{
                                      chevron.transform = CGAffineTransformIdentity;
                                  }];
                                  [UIView addKeyframeWithRelativeStartTime:0.5 relativeDuration:0.25 animations:^{
                                      chevron.transform = CGAffineTransformMakeTranslation(0.0, -5.0);
                                  }];
                                  [UIView addKeyframeWithRelativeStartTime:0.75 relativeDuration:0.25 animations:^{
                                      chevron.transform = CGAffineTransformIdentity;
                                  }];
                              }
                              completion:nil];
}

- (UIButton *)secondaryButtonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[SPKUtils SPKColor_InstagramSecondaryText] forState:UIControlStateNormal];
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleSubheadline weight:UIFontWeightMedium] to:button];
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    button.titleLabel.minimumScaleFactor = 0.75;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

#pragma mark - Sheet

- (CGFloat)compactHeight {
    // Before the sheet has a size, the window it is presented over stands in. Never
    // UIScreen.mainScreen, which is ambiguous on a device with two displays.
    CGFloat width = self.view.bounds.size.width;
    if (width <= 0.0)
        width = (self.view.window ?: self.presentingViewController.view.window).bounds.size.width;
    CGFloat contentWidth = width - self.view.safeAreaInsets.left - self.view.safeAreaInsets.right - 2.0 * kSPKUpdateSheetSideInset;
    CGSize fitting = CGSizeMake(contentWidth, UILayoutFittingCompressedSize.height);
    CGFloat header = [self.headerStack systemLayoutSizeFittingSize:fitting
                                     withHorizontalFittingPriority:UILayoutPriorityRequired
                                           verticalFittingPriority:UILayoutPriorityFittingSizeLevel]
                         .height;
    CGFloat actions = [self.actionsStack systemLayoutSizeFittingSize:fitting
                                       withHorizontalFittingPriority:UILayoutPriorityRequired
                                             verticalFittingPriority:UILayoutPriorityFittingSizeLevel]
                          .height;
    return ceil(kSPKUpdateSheetTopInset + header + kSPKUpdateSheetHeaderToActions + actions + kSPKUpdateSheetBottomInset);
}

/// Two heights: compact for the version, full for the changelog. Dragging up is the same as
/// tapping the swipe hint, so the stretch the system gives a sheet's top edge leads somewhere.
- (void)configureSheet {
    UISheetPresentationController *sheet = self.sheetPresentationController;
    if (!sheet)
        return;
    sheet.delegate = self;
    sheet.prefersGrabberVisible = NO;
    sheet.prefersScrollingExpandsWhenScrolledToEdge = NO;
    if (@available(iOS 16.0, *)) {
        __weak __typeof(self) weakSelf = self;
        UISheetPresentationControllerDetent *compact =
            [UISheetPresentationControllerDetent customDetentWithIdentifier:kSPKUpdateSheetCompactDetent
                                                                   resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> context) {
                                                                       CGFloat height = weakSelf ? [weakSelf compactHeight] : context.maximumDetentValue;
                                                                       return MIN(height, context.maximumDetentValue);
                                                                   }];
        sheet.detents = @[ compact, UISheetPresentationControllerDetent.largeDetent ];
        sheet.selectedDetentIdentifier = kSPKUpdateSheetCompactDetent;
    } else {
        // iOS 15 has no custom heights; half height holds the version on every iPhone.
        sheet.detents = @[ UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent ];
        sheet.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierMedium;
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat scale = self.traitCollection.displayScale;
    self.actionsHairlineHeight.constant = 1.0 / (scale > 0.0 ? scale : 3.0);
    CGFloat width = self.view.bounds.size.width;
    if (width > 0.0 && width != self.measuredWidth) {
        // Text wraps differently at the sheet's real width (and after rotation), so measure again.
        self.measuredWidth = width;
        if (@available(iOS 16.0, *))
            [self.sheetPresentationController invalidateDetents];
    }
    [self updateMorph];
}

/// Crossfades the version header into the changelog by how far the sheet has grown past its
/// compact height. Driven by layout, so a drag scrubs it and a detent change animates it.
- (void)updateMorph {
    CGFloat grown = self.view.bounds.size.height - [self compactHeight] - self.view.safeAreaInsets.bottom;
    CGFloat progress = MIN(MAX(grown / kSPKUpdateSheetMorphDistance, 0.0), 1.0);
    // Dragged back down to the version after the install page was up: growing the sheet again
    // shows the changelog, as before Update was tapped.
    if (self.chooserMode && progress >= 1.0)
        self.chooserReached = YES;
    if (self.chooserMode && self.chooserReached && progress <= 0.0 && !self.handingOff) {
        self.chooserMode = NO;
        self.chooserReached = NO;
    }
    BOOL chooser = self.chooserMode;
    if (progress > 0.0 && !chooser)
        [self.changelogView loadIfNeeded];
    CGFloat outgoing = 1.0 - MIN(progress * 1.6, 1.0);
    CGFloat incoming = MAX(progress * 1.6 - 0.6, 0.0);
    self.headerStack.alpha = outgoing;
    // All three buttons stay under the changelog, so it can be skipped or dismissed from there too.
    // The install page has its own Cancel, so they leave with the header.
    self.changelogView.alpha = chooser ? 0.0 : incoming;
    self.actionsHairline.alpha = self.changelogView.alpha;
    self.actionsStack.alpha = chooser ? outgoing : 1.0;
    self.actionsStack.userInteractionEnabled = self.actionsStack.alpha > 0.5;
    SPKUpdateInstallChooserView *page = self.chooserPage;
    page.alpha = chooser ? incoming : 0.0;
    page.hidden = page.alpha <= 0.0;
    page.userInteractionEnabled = page.alpha >= 0.99;
}

/// Settled at the small height after the install page was up: growing the sheet again shows the
/// changelog. -updateMorph does this mid-drag, but only once the header is fully back, which
/// iOS 15's half height (taller than the version needs) never reaches.
- (void)sheetPresentationControllerDidChangeSelectedDetentIdentifier:(UISheetPresentationController *)sheet {
    if (!self.chooserMode || self.handingOff || [sheet.selectedDetentIdentifier isEqualToString:UISheetPresentationControllerDetentIdentifierLarge])
        return;
    self.chooserMode = NO;
    self.chooserReached = NO;
    [UIView animateWithDuration:kSPKUpdateSheetSwapDuration
                     animations:^{
                         [self updateMorph];
                     }];
}

- (void)expandToChangelog {
    UISheetPresentationController *sheet = self.sheetPresentationController;
    [self.changelogView loadIfNeeded];
    [sheet animateChanges:^{
        sheet.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierLarge;
    }];
}

#pragma mark - Actions

- (void)changelogTapped {
    [self softTap];
    [self expandToChangelog];
}

- (void)softTap {
    [self.softImpact impactOccurred];
    [self.softImpact prepare];
}

- (void)selectionTick {
    [self.selectionFeedback selectionChanged];
    [self.selectionFeedback prepare];
}

- (void)updateTapped {
    [self softTap];
    // A sideloaded install with a signed release opens the app used last straight from here, or
    // asks which app installs it. Everything else hands off to the package manager or the channel.
    if ([SPKUpdateChecker canDownloadUpdate]) {
        if (self.lastSigner)
            [self handOffToSigner:self.lastSigner];
        else
            [self showChooser];
        return;
    }
    [self dismissViewControllerAnimated:YES completion:^{
        [SPKUpdateChecker openUpdateDestination];
    }];
}

- (void)otherAppTapped {
    [self selectionTick];
    [self showChooser];
}

#pragma mark - Install page

- (SPKUpdateInstallChooserView *)buildChooserPage {
    NSString *version = [SPKUpdateChecker displayVersion:[SPKUpdateChecker latestKnownVersion] ?: @""];
    SPKUpdateInstallChooserView *page = [[SPKUpdateInstallChooserView alloc] initWithSigners:self.signers
                                                                          lastUsedIdentifier:self.lastSigner.identifier
                                                                                     version:version];
    page.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:page];
    [NSLayoutConstraint activateConstraints:@[
        [page.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [page.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [page.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [page.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
    __weak __typeof(self) weakSelf = self;
    page.onSelectSigner = ^(SPKUpdateSigner *signer) {
        [weakSelf softTap];
        [weakSelf handOffToSigner:signer];
    };
    page.onSelectOther = ^{
        __typeof(self) strongSelf = weakSelf;
        [strongSelf softTap];
        // Verifies the feed itself, and reuses a download that is already complete.
        [strongSelf dismissViewControllerAnimated:YES completion:^{
            [SPKUpdateDownloadPresenter downloadLatestUpdate];
        }];
    };
    page.onBack = ^{
        [weakSelf selectionTick];
        [weakSelf hideChooser];
    };
    page.onCancel = ^{
        [weakSelf notNowTapped];
    };
    return page;
}

- (void)setSheetDetentLarge:(BOOL)large {
    UISheetPresentationController *sheet = self.sheetPresentationController;
    if (!sheet)
        return;
    NSString *compact = UISheetPresentationControllerDetentIdentifierMedium;
    if (@available(iOS 16.0, *))
        compact = kSPKUpdateSheetCompactDetent;
    NSString *target = large ? UISheetPresentationControllerDetentIdentifierLarge : compact;
    if ([sheet.selectedDetentIdentifier isEqualToString:target])
        return;
    [sheet animateChanges:^{
        sheet.selectedDetentIdentifier = target;
    }];
}

/// Grows the sheet into the install page the way it grows into the changelog, the version header
/// crossfading as it rises; over an open changelog the two just crossfade.
- (void)showChooser {
    if (self.chooserMode)
        return;
    if (!self.chooserPage) {
        self.chooserPage = [self buildChooserPage];
        self.chooserPage.alpha = 0.0;
        self.chooserPage.hidden = YES;
        // Laid out at its final size first, so the height change cannot animate it in from a
        // zero frame.
        [UIView performWithoutAnimation:^{
            [self.view layoutIfNeeded];
        }];
    }
    self.promptWasLarge = [self.sheetPresentationController.selectedDetentIdentifier isEqualToString:UISheetPresentationControllerDetentIdentifierLarge];
    self.chooserMode = YES;
    self.chooserReached = NO;
    if (self.promptWasLarge) {
        [UIView animateWithDuration:kSPKUpdateSheetSwapDuration
                         animations:^{
                             [self updateMorph];
                         }];
    } else {
        [self setSheetDetentLarge:YES];
    }
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.chooserPage.headerView);
}

/// Back: to the changelog if Update was tapped over it, otherwise down to the version.
- (void)hideChooser {
    if (!self.chooserMode || self.handingOff)
        return;
    if (self.promptWasLarge) {
        self.chooserMode = NO;
        self.chooserReached = NO;
        [UIView animateWithDuration:kSPKUpdateSheetSwapDuration
                         animations:^{
                             [self updateMorph];
                         }];
    } else {
        [self setSheetDetentLarge:NO];
        // A detent set from code does not reach the delegate, and iOS 15's half height may never
        // bring -updateMorph to zero, so hand the large height back once the sheet has settled.
        if (@available(iOS 16.0, *)) {
        } else {
            __weak __typeof(self) weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                __typeof(self) strongSelf = weakSelf;
                UISheetPresentationController *sheet = strongSelf.sheetPresentationController;
                if (sheet)
                    [strongSelf sheetPresentationControllerDidChangeSelectedDetentIdentifier:sheet];
            });
        }
    }
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.headerStack);
}

#pragma mark - Handoff

- (void)setHandingOff:(BOOL)handingOff signer:(nullable SPKUpdateSigner *)signer {
    self.handingOff = handingOff;
    [self.chooserPage setBusySigner:handingOff ? signer : nil];
    // Opened from the version page itself, the button says what is happening.
    if (!self.chooserMode) {
        [self.updateButton setTextAnimated:handingOff ? [NSString stringWithFormat:SPKL(@"UPDATE_SHEET_ACTION_OPENING_FORMAT"), signer.name] : self.updateButtonText];
        self.updateButton.enabled = !handingOff;
    }
    // While an app is being opened the sheet stays put, so the outcome has somewhere to show.
    self.modalInPresentation = handingOff || self.announce;
}

/// Verifies the release feed (once), then opens `signer` with the download link of this install's
/// build. The sheet closes once the app opens; otherwise it stays on the install page and says why.
- (void)handOffToSigner:(SPKUpdateSigner *)signer {
    if (self.handingOff)
        return;
    [self setHandingOff:YES signer:signer];
    __weak __typeof(self) weakSelf = self;
    void (^open)(SPKUpdateBuild *) = ^(SPKUpdateBuild *build) {
        if (signer.pastesLink) {
            [weakSelf offerPastedLinkForSigner:signer build:build];
            return;
        }
        [SPKUpdateInstaller openSigner:signer
                              buildURL:build.URL
                            completion:^(BOOL opened) {
                                __typeof(self) strongSelf = weakSelf;
                                if (!strongSelf)
                                    return;
                                [strongSelf setHandingOff:NO signer:nil];
                                if (opened) {
                                    [strongSelf dismissViewControllerAnimated:YES completion:nil];
                                    return;
                                }
                                // Not installed any more: the list is where another one is picked.
                                [strongSelf showChooser];
                                [strongSelf showAlertWithTitle:[NSString stringWithFormat:SPKL(@"UPDATE_INSTALL_OPEN_FAILED_TITLE_FORMAT"), signer.name]
                                                       message:SPKL(@"UPDATE_INSTALL_OPEN_FAILED_MESSAGE")];
                            }];
    };
    if (self.build) {
        open(self.build);
        return;
    }
    [SPKUpdateChecker fetchVerifiedBuildWithCompletion:^(SPKUpdateBuild *build, NSError *error) {
        __typeof(self) strongSelf = weakSelf;
        if (!strongSelf)
            return;
        if (!build) {
            [strongSelf setHandingOff:NO signer:nil];
            [strongSelf showAlertWithTitle:[strongSelf titleForFeedError:error] message:nil];
            return;
        }
        strongSelf.build = build;
        open(build);
    }];
}

/// For an app that cannot take the link from here: copies it, says where to paste it, and opens
/// the app on request.
- (void)offerPastedLinkForSigner:(SPKUpdateSigner *)signer build:(SPKUpdateBuild *)build {
    [self setHandingOff:NO signer:nil];
    UIPasteboard.generalPasteboard.URL = build.URL;
    __weak __typeof(self) weakSelf = self;
    SPKIGAlertAction *openAction = [SPKIGAlertAction actionWithTitle:[NSString stringWithFormat:SPKL(@"UPDATE_INSTALL_PASTE_OPEN_ACTION_FORMAT"), signer.name]
                                                               style:SPKIGAlertActionStyleDefault
                                                             handler:^{
                                                                 [SPKUpdateInstaller openSigner:signer
                                                                                       buildURL:build.URL
                                                                                     completion:^(BOOL opened) {
                                                                                         if (opened)
                                                                                             [weakSelf dismissViewControllerAnimated:YES completion:nil];
                                                                                     }];
                                                             }];
    [SPKIGAlertPresenter presentAlertFromViewController:self
                                                  title:SPKL(@"UPDATE_INSTALL_PASTE_TITLE")
                                                message:[NSString stringWithFormat:SPKL(@"UPDATE_INSTALL_PASTE_LIVECONTAINER_MESSAGE"), signer.name]
                                                actions:@[
                                                    openAction,
                                                    [SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_CANCEL") style:SPKIGAlertActionStyleCancel handler:nil],
                                                ]];
}

- (NSString *)titleForFeedError:(nullable NSError *)error {
    if ([error.domain isEqualToString:SPKUpdateFeedErrorDomain] && error.code == SPKUpdateFeedErrorIncompatibleOS) {
        NSString *version = error.userInfo[SPKUpdateFeedRequiredOSVersionKey] ?: @"";
        return [NSString stringWithFormat:SPKL(@"UPDATE_DOWNLOAD_NEEDS_IOS_FORMAT"), version];
    }
    BOOL network = [error.domain isEqualToString:NSURLErrorDomain] ||
                   ([error.domain isEqualToString:SPKUpdateFeedErrorDomain] && error.code == SPKUpdateFeedErrorNetwork);
    return network ? SPKL(@"UPDATE_DOWNLOAD_FAILED_TITLE") : SPKL(@"UPDATE_DOWNLOAD_VERIFY_FAILED_TITLE");
}

- (void)showAlertWithTitle:(NSString *)title message:(nullable NSString *)message {
    [SPKIGAlertPresenter presentAlertFromViewController:self
                                                  title:title
                                                message:message
                                                actions:@[ [SPKIGAlertAction actionWithTitle:SPKL(@"ALERT_ACTION_OK") style:SPKIGAlertActionStyleCancel handler:nil] ]];
}

#pragma mark - Dismissal

- (void)notNowTapped {
    [self selectionTick];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)skipTapped {
    [self selectionTick];
    [SPKUpdateChecker skipLatestVersion];
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
