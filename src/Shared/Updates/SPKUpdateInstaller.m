//  SPKUpdateInstaller.m

#import "SPKUpdateInstaller.h"

#import "../../InstagramHeaders.h"
#import "../../Utils.h"

@implementation SPKUpdateInstaller

+ (void)presentInstallForFileURL:(NSURL *)fileURL fromViewController:(nullable UIViewController *)presenter {
    UIViewController *host = presenter.view.window ? presenter : topMostController();
    if (!host)
        return;
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[ fileURL ] applicationActivities:nil];
    // Only installers, Files and AirDrop make sense for an app package.
    share.excludedActivityTypes = @[
        UIActivityTypeAssignToContact,
        UIActivityTypePrint,
        UIActivityTypeAddToReadingList,
        UIActivityTypeMarkupAsPDF,
        UIActivityTypeCopyToPasteboard,
        UIActivityTypeSaveToCameraRoll,
        UIActivityTypeMessage,
        UIActivityTypeMail,
    ];
    share.completionWithItemsHandler = ^(UIActivityType activityType, BOOL completed, __unused NSArray *items, NSError *error) {
        SPKLog(@"Update", @"Install handoff %@ via %@%@", completed ? @"done" : @"closed", activityType ?: @"-",
               error ? [@" error " stringByAppendingString:error.localizedDescription] : @"");
    };
    UIPopoverPresentationController *popover = share.popoverPresentationController;
    if (popover) {
        popover.sourceView = host.view;
        popover.sourceRect = CGRectMake(CGRectGetMidX(host.view.bounds), CGRectGetMidY(host.view.bounds), 1.0, 1.0);
        popover.permittedArrowDirections = 0;
    }
    [host presentViewController:share animated:YES completion:nil];
}

@end
