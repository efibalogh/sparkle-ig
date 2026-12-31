#import "SPKStrings.h"
#import "SPKUpdateInstallChooserView.h"

#import "SPKUpdateInstaller.h"
#import "../SPKResourceBundle.h"
#import "../UI/SPKFont.h"
#import "../../AssetUtils.h"
#import "../../Utils.h"

static const CGFloat kSPKChooserIconSize = 46.0;
static const CGFloat kSPKChooserSideInset = 16.0;

#pragma mark - Card

/// A filled card: app icon, name, optional subtitle, and a chevron that turns into a spinner while
/// the app is being opened.
@interface SPKUpdateInstallChoiceCard : UIControl
@property (nonatomic, strong) UIImageView *chevron;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation SPKUpdateInstallChoiceCard

- (instancetype)initWithIcon:(UIView *)icon title:(NSString *)title subtitle:(nullable NSString *)subtitle {
    self = [super initWithFrame:CGRectZero];
    if (!self)
        return nil;
    self.backgroundColor = [SPKUtils SPKColor_InstagramSecondaryBackground];
    self.layer.cornerRadius = 16.0;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    self.accessibilityLabel = subtitle.length ? [NSString stringWithFormat:@"%@, %@", title, subtitle] : title; // SPK_I18N_IGNORE: accessibility join

    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [icon.widthAnchor constraintEqualToConstant:kSPKChooserIconSize],
        [icon.heightAnchor constraintEqualToConstant:kSPKChooserIconSize],
    ]];

    UILabel *titleLabel = [UILabel new];
    titleLabel.text = title;
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleBody weight:UIFontWeightSemibold] to:titleLabel];
    titleLabel.textColor = [SPKUtils SPKColor_InstagramPrimaryText];
    titleLabel.numberOfLines = 0;

    UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[ titleLabel ]];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 2.0;
    if (subtitle.length) {
        UILabel *subtitleLabel = [UILabel new];
        subtitleLabel.text = subtitle;
        [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleSubheadline] to:subtitleLabel];
        subtitleLabel.textColor = [SPKUtils SPKColor_InstagramSecondaryText];
        subtitleLabel.numberOfLines = 0;
        [text addArrangedSubview:subtitleLabel];
    }

    self.chevron = [[UIImageView alloc] initWithImage:[SPKAssetUtils instagramIconNamed:@"chevron_right" pointSize:16.0 renderingMode:UIImageRenderingModeAlwaysTemplate]];
    self.chevron.tintColor = [SPKUtils SPKColor_InstagramTertiaryText];
    self.chevron.contentMode = UIViewContentModeCenter;
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.hidesWhenStopped = YES;
    UIView *accessory = [UIView new];
    accessory.translatesAutoresizingMaskIntoConstraints = NO;
    for (UIView *view in @[ self.chevron, self.spinner ]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [accessory addSubview:view];
        [NSLayoutConstraint activateConstraints:@[
            [view.centerXAnchor constraintEqualToAnchor:accessory.centerXAnchor],
            [view.centerYAnchor constraintEqualToAnchor:accessory.centerYAnchor],
        ]];
    }
    [NSLayoutConstraint activateConstraints:@[
        [accessory.widthAnchor constraintEqualToConstant:24.0],
        [accessory.heightAnchor constraintEqualToConstant:24.0],
    ]];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ icon, text, accessory ]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 14.0;
    row.userInteractionEnabled = NO;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
        [row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12.0],
        [row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12.0],
        [row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14.0],
    ]];
    return self;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15
                          delay:0.0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
                         self.backgroundColor = highlighted ? [SPKUtils SPKColor_InstagramPressedBackground] : [SPKUtils SPKColor_InstagramSecondaryBackground];
                     }
                     completion:nil];
}

- (void)setBusy:(BOOL)busy {
    self.chevron.hidden = busy;
    if (busy)
        [self.spinner startAnimating];
    else
        [self.spinner stopAnimating];
}

@end

#pragma mark - Page

@interface SPKUpdateInstallChooserView ()
@property (nonatomic, copy) NSArray<SPKUpdateSigner *> *signers;
@property (nonatomic, strong) NSMutableArray<SPKUpdateInstallChoiceCard *> *signerCards;
@property (nonatomic, strong) NSMutableArray<UIView *> *borderedIcons;
@property (nonatomic, strong) SPKUpdateInstallChoiceCard *otherCard;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *cancelButton;
@property (nonatomic, strong, readwrite) UIView *headerView;
@property (nonatomic, strong) NSLayoutConstraint *ruleHeight;
@end

@implementation SPKUpdateInstallChooserView

- (instancetype)initWithSigners:(NSArray<SPKUpdateSigner *> *)signers
             lastUsedIdentifier:(nullable NSString *)lastUsedIdentifier
                        version:(NSString *)version {
    self = [super initWithFrame:CGRectZero];
    if (!self)
        return nil;
    self.signers = signers;
    self.signerCards = [NSMutableArray array];
    self.borderedIcons = [NSMutableArray array];

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    [self addSubview:scroll];
    UIView *content = [UIView new];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:content];

    UILabel *title = [UILabel new];
    title.text = SPKL(@"UPDATE_INSTALL_TITLE");
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleTitle2 weight:UIFontWeightBold] to:title];
    title.textColor = [SPKUtils SPKColor_InstagramPrimaryText];
    title.textAlignment = NSTextAlignmentCenter;
    title.numberOfLines = 0;
    title.accessibilityTraits = UIAccessibilityTraitHeader;
    self.headerView = title;

    UILabel *subtitle = [UILabel new];
    subtitle.text = [NSString stringWithFormat:SPKL(@"UPDATE_INSTALL_SUBTITLE_FORMAT"), version];
    [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleCallout] to:subtitle];
    subtitle.textColor = [SPKUtils SPKColor_InstagramSecondaryText];
    subtitle.textAlignment = NSTextAlignmentCenter;
    subtitle.numberOfLines = 0;

    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[ title, subtitle ]];
    header.axis = UILayoutConstraintAxisVertical;
    header.alignment = UIStackViewAlignmentFill;
    header.spacing = 6.0;
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:header];

    UIStackView *cards = [UIStackView new];
    cards.axis = UILayoutConstraintAxisVertical;
    cards.spacing = 10.0;
    cards.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:cards];

    for (SPKUpdateSigner *signer in signers) {
        NSString *subtitleText = [signer.identifier isEqualToString:lastUsedIdentifier] ? SPKL(@"UPDATE_INSTALL_LAST_USED_SUBTITLE") : nil;
        SPKUpdateInstallChoiceCard *card = [[SPKUpdateInstallChoiceCard alloc] initWithIcon:[self iconViewForSigner:signer] title:signer.name subtitle:subtitleText];
        [card addTarget:self action:@selector(signerCardTapped:) forControlEvents:UIControlEventTouchUpInside];
        [cards addArrangedSubview:card];
        [self.signerCards addObject:card];
    }

    // A hairline between handing over a link and doing it by hand.
    UIView *rule = [UIView new];
    rule.backgroundColor = [SPKUtils SPKColor_InstagramSeparator];
    self.ruleHeight = [rule.heightAnchor constraintEqualToConstant:[self hairlineWidth]];
    self.ruleHeight.active = YES;
    if (cards.arrangedSubviews.lastObject)
        [cards setCustomSpacing:16.0 afterView:cards.arrangedSubviews.lastObject];
    [cards addArrangedSubview:rule];
    [cards setCustomSpacing:16.0 afterView:rule];

    self.otherCard = [[SPKUpdateInstallChoiceCard alloc] initWithIcon:[self otherIconView]
                                                                title:SPKL(@"UPDATE_INSTALL_OTHER_TITLE")
                                                             subtitle:SPKL(@"UPDATE_INSTALL_OTHER_SUBTITLE")];
    [self.otherCard addTarget:self action:@selector(otherCardTapped) forControlEvents:UIControlEventTouchUpInside];
    [cards addArrangedSubview:self.otherCard];

    // Back and Cancel side by side under the cards, styled like the version page's Not Now and
    // Skip. They scroll with the cards, so a short sheet still reaches them after the last one.
    self.backButton = [self secondaryButtonWithTitle:SPKL(@"UPDATE_INSTALL_BACK_ACTION") action:@selector(backTapped)];
    self.cancelButton = [self secondaryButtonWithTitle:SPKL(@"ALERT_ACTION_CANCEL") action:@selector(cancelTapped)];
    UIStackView *buttonRow = [[UIStackView alloc] initWithArrangedSubviews:@[ self.backButton, self.cancelButton ]];
    buttonRow.axis = UILayoutConstraintAxisHorizontal;
    buttonRow.distribution = UIStackViewDistributionFillEqually;
    buttonRow.spacing = 12.0;
    buttonRow.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:buttonRow];

    UILayoutGuide *safe = self.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [content.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [content.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
        // At least the visible height, so Back and Cancel sit at the bottom when everything fits.
        [content.heightAnchor constraintGreaterThanOrEqualToAnchor:safe.heightAnchor],

        [header.topAnchor constraintEqualToAnchor:content.topAnchor constant:28.0],
        // The safe area, not the edges: on a folded iPhone Duo the status column covers one side.
        [header.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:24.0],
        [header.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-24.0],

        [cards.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:24.0],
        [cards.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:kSPKChooserSideInset],
        [cards.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-kSPKChooserSideInset],

        // >=, so a tall sheet does not stretch the cards.
        [buttonRow.topAnchor constraintGreaterThanOrEqualToAnchor:cards.bottomAnchor constant:12.0],
        [buttonRow.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:24.0],
        [buttonRow.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-24.0],
        [buttonRow.heightAnchor constraintEqualToConstant:36.0],
        [buttonRow.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-10.0],
    ]];

    return self;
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

/// The app's own icon from Sparkle's bundle, masked like a home screen icon. An app without one
/// gets a plain tile with the app glyph.
- (UIView *)iconViewForSigner:(SPKUpdateSigner *)signer {
    NSString *path = SPKResourcePath([NSString stringWithFormat:@"Images/UpdateSigners/%@.png", signer.iconName]); // SPK_I18N_IGNORE: resource path
    UIImage *raw = path ? [UIImage imageWithContentsOfFile:path] : nil;
    UIImage *image = raw.CGImage ? [UIImage imageWithCGImage:raw.CGImage scale:3.0 orientation:UIImageOrientationUp] : nil;
    if (!image) {
        SPKLog(@"Update", @"No bundled icon for %@", signer.identifier);
        return [self tileWithImage:[SPKAssetUtils instagramIconNamed:@"app" pointSize:24.0 renderingMode:UIImageRenderingModeAlwaysTemplate]];
    }
    UIImageView *view = [[UIImageView alloc] initWithImage:image];
    view.contentMode = UIViewContentModeScaleAspectFill;
    [self maskAsAppIcon:view];
    // Light icons would otherwise blur into a light card.
    view.layer.borderWidth = [self hairlineWidth];
    view.layer.borderColor = [[SPKUtils SPKColor_InstagramSeparator] resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    [self.borderedIcons addObject:view];
    return view;
}

- (UIView *)otherIconView {
    return [self tileWithImage:[SPKAssetUtils instagramIconNamed:@"download" pointSize:24.0 renderingMode:UIImageRenderingModeAlwaysTemplate]];
}

- (UIView *)tileWithImage:(nullable UIImage *)image {
    UIView *tile = [UIView new];
    tile.backgroundColor = [SPKUtils SPKColor_InstagramTertiaryBackground];
    [self maskAsAppIcon:tile];
    UIImageView *glyph = [[UIImageView alloc] initWithImage:image];
    glyph.tintColor = [SPKUtils SPKColor_InstagramPrimaryText];
    glyph.contentMode = UIViewContentModeCenter;
    glyph.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:glyph];
    [NSLayoutConstraint activateConstraints:@[
        [glyph.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
        [glyph.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
    ]];
    return tile;
}

- (void)maskAsAppIcon:(UIView *)view {
    view.layer.cornerRadius = kSPKChooserIconSize * 0.2237;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    view.clipsToBounds = YES;
    view.userInteractionEnabled = NO;
}

/// One pixel of the display this page is on. Never UIScreen.mainScreen, which is ambiguous on a
/// device with two displays.
- (CGFloat)hairlineWidth {
    CGFloat scale = self.traitCollection.displayScale;
    return 1.0 / (scale > 0.0 ? scale : 3.0);
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    CGFloat hairline = [self hairlineWidth];
    self.ruleHeight.constant = hairline;
    for (UIView *icon in self.borderedIcons)
        icon.layer.borderWidth = hairline;
    // CGColor borders do not follow the appearance on their own.
    CGColorRef border = [[SPKUtils SPKColor_InstagramSeparator] resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    for (UIView *icon in self.borderedIcons)
        icon.layer.borderColor = border;
}

#pragma mark - Actions

- (void)signerCardTapped:(SPKUpdateInstallChoiceCard *)card {
    NSUInteger index = [self.signerCards indexOfObject:card];
    if (index != NSNotFound && self.onSelectSigner)
        self.onSelectSigner(self.signers[index]);
}

- (void)otherCardTapped {
    if (self.onSelectOther)
        self.onSelectOther();
}

- (void)backTapped {
    if (self.onBack)
        self.onBack();
}

- (void)cancelTapped {
    if (self.onCancel)
        self.onCancel();
}

- (void)setBusySigner:(nullable SPKUpdateSigner *)signer {
    NSUInteger busyIndex = signer ? [self.signers indexOfObject:signer] : NSNotFound;
    [self.signerCards enumerateObjectsUsingBlock:^(SPKUpdateInstallChoiceCard *card, NSUInteger index, __unused BOOL *stop) {
        [card setBusy:index == busyIndex];
        card.enabled = signer == nil;
        card.alpha = signer == nil || index == busyIndex ? 1.0 : 0.5;
    }];
    self.otherCard.enabled = signer == nil;
    self.otherCard.alpha = signer == nil ? 1.0 : 0.5;
    self.backButton.enabled = signer == nil;
    self.cancelButton.enabled = signer == nil;
}

@end
