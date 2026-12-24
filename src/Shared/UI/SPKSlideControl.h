#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A button that has to be slid from one end to the other, for an action that should
/// not happen by a stray tap. Letting go early slides it back.
///
/// VoiceOver and Voice Control activate it like a normal button.
@interface SPKSlideControl : UIControl

@property (nonatomic, copy, nullable) NSString *text;
/// The knob and the trail behind it.
@property (nonatomic, strong) UIColor *color;
/// From 0 at rest to 1 at the end.
@property (nonatomic, readonly) CGFloat progress;
/// Called when `progress` changes. `animated` when it moves on its own.
@property (nonatomic, copy, nullable) void (^onProgress)(CGFloat progress, BOOL animated);
/// Called when let go at the end. The knob stays there until `resetAnimated:`.
@property (nonatomic, copy, nullable) void (^onComplete)(void);

- (void)setIcon:(nullable UIImage *)icon completedIcon:(nullable UIImage *)completedIcon;
- (void)resetAnimated:(BOOL)animated;

@end

NS_ASSUME_NONNULL_END
