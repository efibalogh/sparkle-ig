// Ties a delivered activity notification to the chat it is about: tapping it opens
// that chat, and opening the chat by any route clears it from Notification Center.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// userInfo for an activity notification about `pk`, in `threadID` when it is known.
/// `ownerPK` is the signed-in account the event reached, since a thread only opens in the
/// account it belongs to. Nil means the active account.
NSDictionary *SPKPresenceNotificationUserInfo(NSString *_Nullable pk, NSString *_Nullable threadID, NSString *_Nullable ownerPK);

/// Opens the chat a tapped activity notification is about. Returns NO when the
/// notification is not one of Sparkle's activity notifications.
BOOL SPKPresenceHandleNotificationTap(NSDictionary *_Nullable userInfo);

/// Call as a chat screen appears and disappears. Appearing clears that chat's
/// delivered activity notifications.
void SPKPresenceNoteChatAppeared(UIViewController *controller);
void SPKPresenceNoteChatDisappeared(UIViewController *controller);

/// Runs `navigate`, a navigation that puts `target` on top of `navigation`, passing whether
/// it should animate. Instagram opens chat links without animation, so the chat a tapped
/// notification leads to is slid in here. Everything else keeps `animated` as it was.
void SPKPresenceNavigate(UINavigationController *navigation, UIViewController *_Nullable target, BOOL animated, void (^navigate)(BOOL animated));

/// Clears for the chat still on screen, for when the app returns to the front on it
/// and no appearance callback runs.
void SPKPresenceClearNotificationsForVisibleChat(void);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
