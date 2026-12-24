#import "SPKSlideControl.h"

#import <objc/message.h>

#import "../../Utils.h"
#import "SPKFont.h"

static CGFloat const kSPKSlideInset = 4.0;
static CGFloat const kSPKSlideCompletion = 0.97;

/// Liquid Glass that reacts to a finger, or nil before iOS 26. The class is not in the build SDK.
static UIVisualEffect *SPKSlideGlass(UIColor *tint) {
    if (@available(iOS 26.0, *)) {
        id glass = [[NSClassFromString(@"UIGlassEffect") alloc] init];
        if (![glass isKindOfClass:[UIVisualEffect class]])
            return nil;
        if ([glass respondsToSelector:@selector(setInteractive:)])
            ((void (*)(id, SEL, BOOL))objc_msgSend)(glass, @selector(setInteractive:), YES);
        if ([glass respondsToSelector:@selector(setTintColor:)])
            ((void (*)(id, SEL, id))objc_msgSend)(glass, @selector(setTintColor:), tint);
        return glass;
    }
    return nil;
}

@interface SPKSlideControl () <UIGestureRecognizerDelegate>
@property (nonatomic, readwrite) CGFloat progress;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) CAGradientLayer *shimmer;
/// Clips the text and the trail. The knob is outside, so its glass can grow past the edge.
@property (nonatomic, strong) UIView *track;
@property (nonatomic, strong) UIView *trail;
@property (nonatomic, strong) UIView *knob;
@property (nonatomic, strong, nullable) UIVisualEffectView *glass;
/// What the glass is tinted with now.
@property (nonatomic, strong, nullable) UIColor *glassTint;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong, nullable) UIImage *icon;
@property (nonatomic, strong, nullable) UIImage *completedIcon;
@property (nonatomic, strong) UIImpactFeedbackGenerator *endFeedback;
@property (nonatomic) CGFloat dragStart;
@property (nonatomic) BOOL atEnd;
@property (nonatomic) BOOL completed;
@end

@implementation SPKSlideControl

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _track = [UIView new];
        _track.backgroundColor = [SPKUtils SPKColor_InstagramSecondaryBackground];
        _track.clipsToBounds = YES;
        _track.userInteractionEnabled = NO;
        [self addSubview:_track];

        _label = [UILabel new];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.textColor = [SPKUtils SPKColor_InstagramPrimaryText];
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.6;
        [SPKFont apply:[SPKFont fontForStyle:SPKFontStyleBody weight:UIFontWeightSemibold] to:_label];
        [_track addSubview:_label];

        // A light band that passes over the text towards the end of the track.
        _shimmer = [CAGradientLayer layer];
        _shimmer.colors = @[
            (id)[UIColor colorWithWhite:0.0 alpha:0.45].CGColor,
            (id)UIColor.blackColor.CGColor,
            (id)[UIColor colorWithWhite:0.0 alpha:0.45].CGColor,
        ];
        _label.layer.mask = _shimmer;

        _trail = [UIView new];
        [_track addSubview:_trail];
        _knob = [UIView new];
        [self addSubview:_knob];
        UIVisualEffect *effect = SPKSlideGlass(nil);
        if (effect) {
            _glass = [[UIVisualEffectView alloc] initWithEffect:effect];
            [_knob addSubview:_glass];
        }
        _iconView = [UIImageView new];
        _iconView.contentMode = UIViewContentModeCenter;
        _iconView.tintColor = UIColor.whiteColor;
        [_glass ? _glass.contentView : _knob addSubview:_iconView];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panned:)];
        pan.delegate = self;
        [self addGestureRecognizer:pan];
        [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)]];

        _endFeedback = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid];
        self.color = [SPKUtils SPKColor_InstagramBlue];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(updateShimmer)
                                                     name:UIAccessibilityReduceMotionStatusDidChangeNotification
                                                   object:nil];
        // Core Animation drops running animations in the background.
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(updateShimmer)
                                                     name:UIApplicationWillEnterForegroundNotification
                                                   object:nil];
    }
    return self;
}

#pragma mark - Appearance

- (void)setText:(NSString *)text {
    _text = [text copy];
    self.label.text = text;
    self.accessibilityLabel = text;
}

- (void)setColor:(UIColor *)color {
    _color = color;
    self.trail.backgroundColor = [color colorWithAlphaComponent:0.25];
    [self updateKnob];
}

- (void)updateKnob {
    self.trail.alpha = self.enabled ? 1.0 : 0.35;
    if (!self.glass) {
        self.knob.backgroundColor = self.color;
        self.knob.alpha = self.trail.alpha;
        return;
    }
    // Glass loses its material when it is see-through itself, so only its tint is.
    UIColor *tint = [[self.color resolvedColorWithTraitCollection:self.traitCollection] colorWithAlphaComponent:self.enabled ? 0.8 : 0.3];
    if ([tint isEqual:self.glassTint])
        return;
    self.glassTint = tint;
    self.glass.effect = SPKSlideGlass(tint);
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self updateKnob];
}

- (void)setIcon:(UIImage *)icon completedIcon:(UIImage *)completedIcon {
    self.icon = icon;
    self.completedIcon = completedIcon;
    self.iconView.image = self.atEnd ? completedIcon : icon;
}

- (void)setEnabled:(BOOL)enabled {
    if (enabled == self.enabled)
        return;
    [super setEnabled:enabled];
    [self updateKnob];
    self.accessibilityTraits = UIAccessibilityTraitButton | (enabled ? 0 : UIAccessibilityTraitNotEnabled);
    [self setNeedsLayout];
    [self updateShimmer];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateShimmer];
}

- (void)updateShimmer {
    [self.shimmer removeAnimationForKey:@"shimmer"];
    self.shimmer.locations = @[ @1.0, @1.5, @2.0 ];
    // Without motion the text is simply solid.
    BOOL moves = self.window && self.enabled && !UIAccessibilityIsReduceMotionEnabled();
    self.label.layer.mask = moves || !self.enabled ? self.shimmer : nil;
    if (!moves)
        return;
    CABasicAnimation *sweep = [CABasicAnimation animationWithKeyPath:@"locations"];
    sweep.fromValue = @[ @(-0.6), @(-0.3), @0.0 ];
    sweep.toValue = @[ @1.0, @1.3, @1.6 ];
    sweep.duration = 1.8;
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[ sweep ];
    group.duration = 2.6;
    group.repeatCount = HUGE_VALF;
    [self.shimmer addAnimation:group forKey:@"shimmer"];
}

#pragma mark - Layout

- (BOOL)rightToLeft {
    return self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
}

- (CGFloat)knobSize {
    return self.bounds.size.height - 2.0 * kSPKSlideInset;
}

- (CGFloat)travel {
    return MAX(1.0, self.bounds.size.width - [self knobSize] - 2.0 * kSPKSlideInset);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat height = self.bounds.size.height;
    CGFloat width = self.bounds.size.width;
    CGFloat knob = [self knobSize];
    CGFloat offset = kSPKSlideInset + self.progress * [self travel];
    BOOL flipped = [self rightToLeft];
    self.track.frame = self.bounds;
    self.track.layer.cornerRadius = height / 2.0;

    self.knob.layer.cornerRadius = knob / 2.0;
    // Bounds and center, because a nudge may have the knob transformed.
    self.knob.bounds = CGRectMake(0.0, 0.0, knob, knob);
    self.knob.center = CGPointMake(flipped ? width - offset - knob / 2.0 : offset + knob / 2.0, height / 2.0);
    self.glass.frame = self.knob.bounds;
    self.glass.layer.cornerRadius = knob / 2.0;
    self.iconView.frame = self.knob.bounds;
    CGFloat trail = offset + knob + kSPKSlideInset;
    self.trail.layer.cornerRadius = height / 2.0;
    self.trail.frame = CGRectMake(flipped ? width - trail : 0.0, 0.0, trail, height);

    // Clear of the knob on one side, and by the same amount on the other to stay centred.
    self.label.frame = CGRectInset(self.bounds, knob + 3.0 * kSPKSlideInset, 0.0);
    self.label.alpha = MAX(0.0, 1.0 - self.progress * 2.0);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.shimmer.frame = self.label.bounds;
    self.shimmer.startPoint = CGPointMake(flipped ? 1.0 : 0.0, 0.5);
    self.shimmer.endPoint = CGPointMake(flipped ? 0.0 : 1.0, 0.5);
    [CATransaction commit];
}

#pragma mark - Sliding

- (void)moveTo:(CGFloat)progress animated:(BOOL)animated {
    self.progress = MIN(MAX(progress, 0.0), 1.0);
    BOOL atEnd = self.progress >= kSPKSlideCompletion;
    if (atEnd != self.atEnd) {
        self.atEnd = atEnd;
        self.iconView.image = atEnd ? self.completedIcon : self.icon;
        if (atEnd)
            [self.endFeedback impactOccurred];
    }
    [self setNeedsLayout];
    if (self.onProgress)
        self.onProgress(self.progress, animated);
    if (!animated) {
        [self layoutIfNeeded];
        return;
    }
    [UIView animateWithDuration:0.45
                          delay:0.0
         usingSpringWithDamping:0.8
          initialSpringVelocity:0.0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ [self layoutIfNeeded]; }
                     completion:nil];
}

- (void)resetAnimated:(BOOL)animated {
    self.completed = NO;
    if (self.progress > 0.0)
        [self moveTo:0.0 animated:animated];
}

- (void)complete {
    if (self.completed || !self.enabled)
        return;
    self.completed = YES;
    if (self.onComplete)
        self.onComplete();
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer {
    if (!self.enabled || self.completed)
        return NO;
    if (![recognizer isKindOfClass:[UIPanGestureRecognizer class]])
        return YES;
    // Only a sideways drag that starts on the knob, so a swipe across the button does
    // nothing and pulling the sheet down still works.
    UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)recognizer;
    CGPoint moved = [pan translationInView:self];
    CGPoint now = [pan locationInView:self];
    CGPoint start = CGPointMake(now.x - moved.x, now.y - moved.y);
    return fabs(moved.x) > fabs(moved.y) && CGRectContainsPoint(CGRectInset(self.knob.frame, -16.0, -16.0), start);
}

- (void)panned:(UIPanGestureRecognizer *)pan {
    CGFloat moved = [pan translationInView:self].x * ([self rightToLeft] ? -1.0 : 1.0);
    switch (pan.state) {
    case UIGestureRecognizerStateBegan:
        self.dragStart = self.progress;
        [self.endFeedback prepare];
        [self moveTo:self.dragStart + moved / [self travel] animated:NO];
        break;
    case UIGestureRecognizerStateChanged:
        [self moveTo:self.dragStart + moved / [self travel] animated:NO];
        break;
    case UIGestureRecognizerStateEnded:
        if (self.atEnd) {
            [self moveTo:1.0 animated:YES];
            [self complete];
        } else {
            [self moveTo:0.0 animated:YES];
        }
        break;
    default:
        [self moveTo:0.0 animated:YES];
        break;
    }
}

/// A tap only shows which way to go.
- (void)tapped {
    if (UIAccessibilityIsReduceMotionEnabled())
        return;
    CGFloat nudge = [self rightToLeft] ? -14.0 : 14.0;
    [UIView animateWithDuration:0.14
        delay:0.0
        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
        animations:^{ self.knob.transform = CGAffineTransformMakeTranslation(nudge, 0.0); }
        completion:^(__unused BOOL finished) {
            [UIView animateWithDuration:0.5
                                  delay:0.0
                 usingSpringWithDamping:0.5
                  initialSpringVelocity:0.0
                                options:UIViewAnimationOptionAllowUserInteraction
                             animations:^{ self.knob.transform = CGAffineTransformIdentity; }
                             completion:nil];
        }];
}

- (BOOL)accessibilityActivate {
    if (!self.enabled || self.completed)
        return NO;
    [self moveTo:1.0 animated:YES];
    [self complete];
    return YES;
}

@end
