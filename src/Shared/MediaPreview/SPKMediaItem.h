#import <UIKit/UIKit.h>

@class SPKGalleryFile, SPKGallerySaveMetadata;

NS_ASSUME_NONNULL_BEGIN

/// Continues the Instagram video an item was expanded from at `time`. Called with
/// `settled` NO as the viewer starts closing, so the source can load that position
/// during the dismissal, then once more with YES after the viewer is gone.
typedef void (^SPKPlaybackReturnHandler)(NSTimeInterval time, BOOL settled);

typedef NS_ENUM(NSInteger, SPKMediaItemType) {
    SPKMediaItemTypeImage = 1,
    SPKMediaItemTypeVideo = 2,
    SPKMediaItemTypeAudio = 3,
};

@interface SPKMediaItem : NSObject

@property (nonatomic) SPKMediaItemType mediaType;
@property (nonatomic, strong, nullable) NSURL *fileURL;
@property (nonatomic, strong, nullable) NSURL *resolvedFileURL;
@property (nonatomic, strong, nullable) UIImage *image;
@property (nonatomic, strong, nullable) UIImage *thumbnail;
@property (nonatomic, strong, nullable) id sourceMediaObject;
/// The post a carousel child belongs to, for post-level metadata and 4K lookups in bulk saves.
@property (nonatomic, strong, nullable) id parentMediaObject;
@property (nonatomic, copy, nullable) NSString *title;
/// When >= 0, `SPKGallerySaveMetadata.source` uses this value (`SPKGallerySource`). Default -1 = not set.
@property (nonatomic, assign) NSInteger gallerySaveSource;
@property (nonatomic, strong, nullable) SPKGallerySaveMetadata *galleryMetadata;
@property (nonatomic, strong, nullable) SPKGalleryFile *galleryFile;
@property (nonatomic, assign) BOOL isFromGallery;
/// Seconds into the video where the first playback starts, carried over from the
/// Instagram player the item was expanded from. 0 starts from the beginning.
@property (nonatomic, assign) NSTimeInterval startTime;
/// Where the viewer's playback of this item stopped, recorded when its player is
/// torn down. -1 when it never played.
@property (nonatomic, assign) NSTimeInterval lastPlaybackTime;
/// Lets the Instagram player the item was expanded from continue from where the
/// viewer stopped. Released after the call made once the viewer is gone.
@property (nonatomic, copy, nullable) SPKPlaybackReturnHandler playbackReturnHandler;

+ (instancetype)itemWithFileURL:(NSURL *)url;
+ (instancetype)itemWithImage:(UIImage *)image;
+ (instancetype)itemWithGalleryFile:(SPKGalleryFile *)file;
+ (SPKMediaItemType)mediaTypeForFileExtension:(NSString *)extension;

@end

NS_ASSUME_NONNULL_END
