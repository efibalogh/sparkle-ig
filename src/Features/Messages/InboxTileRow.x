#import "../../Shared/MobileConfig/SPKMobileConfigOverrides.h"
#import "../../Utils.h"
#import <objc/message.h>

// Some accounts get a server-gated inbox header in place of the notes tray: one
// horizontal row of tiles (your note, notes, Instants, stories, map, ...). Its
// collection view is fed by a Swift diffable data source keyed by a tile-type
// enum, and Swift's apply reaches UIKit's ObjC data source with each key boxed
// so that it describes itself as "<Module>.<Type>.FriendAppType.<case>". Tiles a
// Sparkle setting hides are dropped from the snapshot before it is applied, so
// they are never created and the row lays out without a gap:
//   map       Hide Friends Map        (msgs_hide_friends_map)
//   instants  Hide Instants in Inbox  (instants_hide_in_inbox)
// The classic notes tray and Instants card stack are handled by their own files.

static NSString *const kSPKTileTypePrefix = @"IGDirectFriendAppsEntry.FriendAppType.";

// Returns the tile case a key names ("map", "instants", ...), or nil when the key
// is not a tile-row key.
static NSString *SPKInboxTileCase(id identifier) {
    if (!identifier)
        return nil;
    // Swift enum keys arrive boxed in __SwiftValue. Describing a key goes through
    // Swift reflection, so every other kind of key is rejected by class first.
    static Class swiftValueClass;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        swiftValueClass = NSClassFromString(@"__SwiftValue");
    });
    if (swiftValueClass ? ![identifier isKindOfClass:swiftValueClass]
                        : ([identifier isKindOfClass:[NSString class]] || [identifier isKindOfClass:[NSNumber class]]))
        return nil;
    NSString *description = [identifier description];
    NSRange range = [description rangeOfString:kSPKTileTypePrefix options:NSBackwardsSearch];
    if (range.location == NSNotFound)
        return nil;
    return [description substringFromIndex:NSMaxRange(range)];
}

static BOOL SPKInboxTileIsHidden(NSString *tileCase) {
    if ([tileCase isEqualToString:@"map"])
        return [SPKUtils getBoolPref:@"msgs_hide_friends_map"];
    if ([tileCase isEqualToString:@"instants"])
        return [SPKUtils getBoolPref:@"instants_hide_in_inbox"];
    return NO;
}

static BOOL SPKInboxTilesAnyHidden(void) {
    return [SPKUtils getBoolPref:@"msgs_hide_friends_map"] || [SPKUtils getBoolPref:@"instants_hide_in_inbox"];
}

// A later partial update (reconfigure a tile when its badge or presence changes,
// insert next to it) can name a hidden tile that is absent from a snapshot this
// file filtered, and UIKit throws on unknown identifiers. Only such absent
// hidden keys are dropped; every other call is left alone.
static BOOL SPKSnapshotLacksHiddenTile(id snapshot, id identifier) {
    if (!SPKInboxTileIsHidden(SPKInboxTileCase(identifier)))
        return NO;
    SEL containsSelector = NSSelectorFromString(@"containsItemIdentifier:");
    if (![snapshot respondsToSelector:containsSelector])
        return NO;
    return !((BOOL (*)(id, SEL, id))objc_msgSend)(snapshot, containsSelector, identifier);
}

static NSArray *SPKIdentifiersWithoutAbsentHiddenTiles(id snapshot, NSArray *identifiers) {
    if (![identifiers isKindOfClass:[NSArray class]] || !SPKInboxTilesAnyHidden())
        return identifiers;
    NSIndexSet *absent = [identifiers indexesOfObjectsPassingTest:^BOOL(id identifier, NSUInteger idx, BOOL *stop) {
        return SPKSnapshotLacksHiddenTile(snapshot, identifier);
    }];
    if (absent.count == 0)
        return identifiers;
    NSMutableArray *kept = [identifiers mutableCopy];
    [kept removeObjectsAtIndexes:absent];
    return kept;
}

// Returns the snapshot to apply: the original when there is nothing to drop,
// otherwise a copy (or, failing that, the original) without the hidden tiles.
static id SPKSnapshotWithoutHiddenTiles(id snapshot) {
    if (!snapshot || !SPKInboxTilesAnyHidden())
        return snapshot;

    // The row's data source reports no collection view while it applies, so the
    // row is recognized by its keys alone: the tile-type enum is used nowhere
    // else. The row holds a handful of tiles, so larger lists are skipped before
    // the key array is built or any key is described.
    SEL countSelector = NSSelectorFromString(@"numberOfItems");
    if ([snapshot respondsToSelector:countSelector]) {
        NSInteger count = ((NSInteger (*)(id, SEL))objc_msgSend)(snapshot, countSelector);
        if (count <= 0 || count > 16)
            return snapshot;
    }
    SEL identifiersSelector = NSSelectorFromString(@"itemIdentifiers");
    if (![snapshot respondsToSelector:identifiersSelector])
        return snapshot;
    NSArray *identifiers = ((id (*)(id, SEL))objc_msgSend)(snapshot, identifiersSelector);
    if (![identifiers isKindOfClass:[NSArray class]] || identifiers.count == 0 || identifiers.count > 16)
        return snapshot;
    NSMutableArray *hidden = [NSMutableArray array];
    for (id identifier in identifiers) {
        if (SPKInboxTileIsHidden(SPKInboxTileCase(identifier)))
            [hidden addObject:identifier];
    }
    if (hidden.count == 0)
        return snapshot;

    SEL deleteSelector = NSSelectorFromString(@"deleteItemsWithIdentifiers:");
    id filtered = [snapshot conformsToProtocol:@protocol(NSCopying)] ? [snapshot copy] : snapshot;
    if (![filtered respondsToSelector:deleteSelector])
        return snapshot;
    @try {
        ((void (*)(id, SEL, id))objc_msgSend)(filtered, deleteSelector, hidden);
    } @catch (__unused NSException *exception) {
        return snapshot;
    }
    static dispatch_once_t logToken;
    dispatch_once(&logToken, ^{
        SPKLog(@"General", @"[Sparkle] Hiding inbox tiles");
    });
    return filtered;
}

@interface __UIDiffableDataSource : NSObject
@end

@interface __UIDiffableDataSourceSnapshot : NSObject
- (void)appendItemsWithIdentifiers:(NSArray *)identifiers;
@end

%group SPKInboxTileRowHooks

%hook __UIDiffableDataSource
- (void)applyDifferencesFromSnapshot:(id)snapshot animatingDifferences:(BOOL)animating completion:(id)completion {
    %orig(SPKSnapshotWithoutHiddenTiles(snapshot), animating, completion);
}

- (void)reloadFromSnapshot:(id)snapshot completion:(id)completion {
    %orig(SPKSnapshotWithoutHiddenTiles(snapshot), completion);
}
%end

%hook __UIDiffableDataSourceSnapshot
- (void)reconfigureItemsWithIdentifiers:(NSArray *)identifiers {
    %orig(SPKIdentifiersWithoutAbsentHiddenTiles(self, identifiers));
}

- (void)reloadItemsWithIdentifiers:(NSArray *)identifiers {
    %orig(SPKIdentifiersWithoutAbsentHiddenTiles(self, identifiers));
}

- (void)insertItemsWithIdentifiers:(NSArray *)identifiers afterItemWithIdentifier:(id)anchor {
    if (SPKSnapshotLacksHiddenTile(self, anchor)) {
        [self appendItemsWithIdentifiers:identifiers];
        return;
    }
    %orig;
}

- (void)insertItemsWithIdentifiers:(NSArray *)identifiers beforeItemWithIdentifier:(id)anchor {
    if (SPKSnapshotLacksHiddenTile(self, anchor)) {
        [self appendItemsWithIdentifiers:identifiers];
        return;
    }
    %orig;
}

- (void)moveItemWithIdentifier:(id)identifier afterItemWithIdentifier:(id)anchor {
    if (SPKSnapshotLacksHiddenTile(self, identifier) || SPKSnapshotLacksHiddenTile(self, anchor))
        return;
    %orig;
}

- (void)moveItemWithIdentifier:(id)identifier beforeItemWithIdentifier:(id)anchor {
    if (SPKSnapshotLacksHiddenTile(self, identifier) || SPKSnapshotLacksHiddenTile(self, anchor))
        return;
    %orig;
}
%end

%end

#if SPK_DEV
// Developer switch: answers yes for the gate of the tile-row inbox header
// (config 139728, param 0) so accounts outside the rollout can test against it.
static void SPKInstallInboxTileRowDevOverride(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SPKMobileConfigParamSpec const specs[] = {{0, SPKMobileConfigParamTypeBool}};
        unsigned long long params[1] = {0};
        if (!SPKMobileConfigResolveParams(139728, specs, 1, params)) {
            SPKLog(@"General", @"[Sparkle] Tile-row inbox gate not resolved");
            return;
        }
        SPKMobileConfigOverrideBool(params[0], @"msgs_dev_force_friend_apps_inbox", YES);
    });
}
#endif

static void SPKInstallInboxTileRowHooksNow(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKInboxTileRowHooks);
    });
}

void SPKInstallInboxTileRowHooksIfEnabled(void) {
#if SPK_DEV
    if ([SPKUtils getBoolPref:@"msgs_dev_force_friend_apps_inbox"])
        SPKInstallInboxTileRowDevOverride();
#endif
    // The data source hooks apply to every diffable list in the app, so they are
    // only installed when a setting hides a tile. Hide Instants in Inbox applies
    // live, so turning it on later installs them then; the row drops the tile on
    // its next update.
    if (SPKInboxTilesAnyHidden()) {
        SPKInstallInboxTileRowHooksNow();
        return;
    }
    static dispatch_once_t observerToken;
    dispatch_once(&observerToken, ^{
        [[NSNotificationCenter defaultCenter] addObserverForName:@"SPKInstantsHideInInboxDidChangeNotification"
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(__unused NSNotification *note) {
                                                          if (SPKInboxTilesAnyHidden())
                                                              SPKInstallInboxTileRowHooksNow();
                                                      }];
    });
}
