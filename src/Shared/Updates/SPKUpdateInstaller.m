//  SPKUpdateInstaller.m

#import "SPKUpdateInstaller.h"

#import "../../InstagramHeaders.h"
#import "../../Utils.h"

static NSString *const kSPKLastSignerKey = @"app_update_last_signer";
static NSString *const kSPKVariantNoExtensions = @"no-ext";

typedef NSArray<NSURL *> *_Nonnull (^SPKSignerURLBuilder)(NSURL *buildURL);

@interface SPKUpdateSigner ()
@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *name;
@property (nonatomic, copy, readwrite) NSString *iconName;
@property (nonatomic, assign, readwrite) BOOL pastesLink;
@property (nonatomic, copy) SPKSignerURLBuilder builder;
@end

/// YES when another app answers `scheme`. Only works for schemes the app declares as queried
/// (the sideload build adds Sparkle's to Instagram's list); anything else reads as not installed.
static BOOL SPKCanOpenScheme(NSString *scheme) {
    NSURL *url = [NSURL URLWithString:[scheme stringByAppendingString:@"://"]];
    return url && [UIApplication.sharedApplication canOpenURL:url];
}

/// LiveContainer runs this copy as a guest in its own process and keeps its own bundle reachable
/// through +[NSUserDefaults lcMainBundle].
static BOOL SPKIsLiveContainerGuest(void) {
    SEL selector = NSSelectorFromString(@"lcMainBundle");
    if ([NSUserDefaults respondsToSelector:selector]) {
        NSBundle *(*getter)(id, SEL) = (NSBundle * (*)(id, SEL))[NSUserDefaults methodForSelector:selector];
        NSBundle *host = getter(NSUserDefaults.class, selector);
        if ([host isKindOfClass:NSBundle.class] && ![host.bundlePath isEqualToString:NSBundle.mainBundle.bundlePath])
            return YES;
    }
    return getenv("LC_HOME_PATH") != NULL;
}

/// The URL scheme of the LiveContainer this guest runs in: "livecontainer", or "livecontainer2"
/// and so on for extra copies.
static NSString *SPKLiveContainerScheme(void) {
    SEL selector = NSSelectorFromString(@"lcAppUrlScheme");
    if ([NSUserDefaults respondsToSelector:selector]) {
        NSString *(*getter)(id, SEL) = (NSString * (*)(id, SEL))[NSUserDefaults methodForSelector:selector];
        NSString *scheme = getter(NSUserDefaults.class, selector);
        if ([scheme isKindOfClass:NSString.class] && scheme.length)
            return scheme;
    }
    return @"livecontainer";
}

/// `prefix` followed by the download URL as is: these apps take everything after their marker as
/// the URL and only accept https.
static NSArray<NSURL *> *SPKSignerAppendedURL(NSString *prefix, NSURL *buildURL) {
    NSURL *url = [NSURL URLWithString:[prefix stringByAppendingString:buildURL.absoluteString]];
    return url ? @[ url ] : @[];
}

/// `<scheme>://install?url=<download URL>`, read back through URL query items.
static NSArray<NSURL *> *SPKSignerQueryURLs(NSArray<NSString *> *schemes, NSURL *buildURL) {
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    for (NSString *scheme in schemes) {
        NSURLComponents *components = [NSURLComponents new];
        components.scheme = scheme;
        components.host = @"install";
        // Encoded by hand: query items leave "&", "=" and "+" alone, which would split the value.
        NSMutableCharacterSet *allowed = [NSCharacterSet.URLQueryAllowedCharacterSet mutableCopy];
        [allowed removeCharactersInString:@"&=+"];
        NSString *value = [buildURL.absoluteString stringByAddingPercentEncodingWithAllowedCharacters:allowed];
        if (!value)
            continue;
        components.percentEncodedQuery = [@"url=" stringByAppendingString:value];
        if (components.URL)
            [urls addObject:components.URL];
    }
    return urls;
}

@implementation SPKUpdateSigner

+ (instancetype)signerWithIdentifier:(NSString *)identifier name:(NSString *)name builder:(SPKSignerURLBuilder)builder {
    SPKUpdateSigner *signer = [SPKUpdateSigner new];
    signer.identifier = identifier;
    signer.name = name;
    signer.iconName = identifier;
    signer.builder = builder;
    return signer;
}

+ (NSArray<SPKUpdateSigner *> *)signersForVariant:(NSString *)variant {
    // Only the classic build installs from a link, and it registers "altstore-classic" for itself.
    // Plain "altstore" is also claimed by the marketplace edition, which would take the link and
    // install nothing.
    SPKUpdateSigner *altStore = [self signerWithIdentifier:@"altstore"
                                                      name:@"AltStore"
                                                   builder:^NSArray<NSURL *> *(NSURL *buildURL) {
                                                       return SPKSignerQueryURLs(@[ @"altstore-classic" ], buildURL);
                                                   }];
    SPKUpdateSigner *sideStore = [self signerWithIdentifier:@"sidestore"
                                                       name:@"SideStore"
                                                    builder:^NSArray<NSURL *> *(NSURL *buildURL) {
                                                        return SPKSignerQueryURLs(@[ @"sidestore" ], buildURL);
                                                    }];
    // RyukSign has no install link of its own and answers Feather's, so the two share a row named
    // after the one installed. RyukSign also registers "ryuksign"; with both installed iOS picks
    // which one opens Feather's link, and the row says RyukSign. When neither can be queried (an
    // older build, or under LiveContainer) both names show.
    SPKUpdateSigner *feather = [self signerWithIdentifier:@"feather"
                                                     name:@"Feather / RyukSign"
                                                  builder:^NSArray<NSURL *> *(NSURL *buildURL) {
                                                      return SPKSignerAppendedURL(@"feather://install/", buildURL);
                                                  }];
    if (SPKCanOpenScheme(@"ryuksign")) {
        feather.name = @"RyukSign";
        feather.iconName = @"ryuksign";
    } else if (SPKCanOpenScheme(@"feather")) {
        feather.name = @"Feather";
    }
    SPKUpdateSigner *ksign = [self signerWithIdentifier:@"ksign"
                                                   name:@"KSign"
                                                builder:^NSArray<NSURL *> *(NSURL *buildURL) {
                                                    return SPKSignerAppendedURL(@"ksign://install/", buildURL);
                                                }];
    SPKUpdateSigner *flareStore = [self signerWithIdentifier:@"flarestore"
                                                        name:@"FlareStore"
                                                     builder:^NSArray<NSURL *> *(NSURL *buildURL) {
                                                         return SPKSignerAppendedURL(@"flarestore://downloadApp=", buildURL);
                                                     }];
    NSMutableArray<SPKUpdateSigner *> *signers = [NSMutableArray array];
    // A running guest cannot hand LiveContainer an install link: LiveContainer answers it with
    // "restart to install" and drops it. So the link is copied, LiveContainer's own page is opened
    // (it asks before leaving this app), and the link is pasted into its Install from URL.
    if (SPKIsLiveContainerGuest()) {
        SPKUpdateSigner *liveContainer = [self signerWithIdentifier:@"livecontainer"
                                                               name:@"LiveContainer"
                                                            builder:^NSArray<NSURL *> *(__unused NSURL *buildURL) {
                                                                NSURL *url = [NSURL URLWithString:[SPKLiveContainerScheme() stringByAppendingString:@"://livecontainer-launch?bundle-name=ui"]];
                                                                return url ? @[ url ] : @[];
                                                            }];
        liveContainer.pastesLink = YES;
        [signers addObject:liveContainer];
    }
    if ([variant isEqualToString:kSPKVariantNoExtensions])
        [signers addObjectsFromArray:@[ altStore, sideStore, feather, ksign, flareStore ]];
    else
        [signers addObjectsFromArray:@[ feather, ksign, flareStore ]];
    return signers;
}

- (NSArray<NSURL *> *)installURLsForBuildURL:(NSURL *)buildURL {
    if (![buildURL.scheme.lowercaseString isEqualToString:@"https"])
        return @[];
    return self.builder(buildURL);
}

@end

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

/// Tries each link in turn. Most of these schemes are not declared as queried, so canOpenURL:
/// cannot tell whether the app is installed; opening and checking the result can.
+ (void)openURLs:(NSArray<NSURL *> *)urls index:(NSUInteger)index signer:(SPKUpdateSigner *)signer completion:(void (^)(BOOL opened))completion {
    if (index >= urls.count) {
        SPKLog(@"Update", @"No app opened the %@ install link", signer.identifier);
        completion(NO);
        return;
    }
    NSURL *url = urls[index];
    [UIApplication.sharedApplication openURL:url
                                     options:@{}
                           completionHandler:^(BOOL success) {
                               dispatch_async(dispatch_get_main_queue(), ^{
                                   if (!success) {
                                       [self openURLs:urls index:index + 1 signer:signer completion:completion];
                                       return;
                                   }
                                   SPKLog(@"Update", @"Handed the update to %@ via %@://", signer.identifier, url.scheme);
                                   [NSUserDefaults.standardUserDefaults setObject:signer.identifier forKey:kSPKLastSignerKey];
                                   completion(YES);
                               });
                           }];
}

+ (void)openSigner:(SPKUpdateSigner *)signer buildURL:(NSURL *)buildURL completion:(void (^)(BOOL opened))completion {
    [self openURLs:[signer installURLsForBuildURL:buildURL] index:0 signer:signer completion:completion];
}

+ (nullable NSString *)lastUsedSignerIdentifier {
    id value = [NSUserDefaults.standardUserDefaults objectForKey:kSPKLastSignerKey];
    return [value isKindOfClass:NSString.class] ? value : nil;
}

+ (nullable SPKUpdateSigner *)lastUsedSignerForVariant:(NSString *)variant {
    NSString *identifier = [self lastUsedSignerIdentifier];
    for (SPKUpdateSigner *signer in [SPKUpdateSigner signersForVariant:variant]) {
        if ([signer.identifier isEqualToString:identifier])
            return signer;
    }
    return nil;
}

@end
