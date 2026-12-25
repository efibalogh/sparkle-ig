#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Makes the chat about to open for `threadId` start at `messageId` (a server id)
/// instead of at its newest message. A nil `messageId` clears an earlier request.
FOUNDATION_EXPORT void SPKChatPreviewOpenThreadAtMessage(NSString *threadId, NSString *_Nullable messageId);

NS_ASSUME_NONNULL_END
