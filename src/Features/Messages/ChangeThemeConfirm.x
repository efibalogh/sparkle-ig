#import <objc/runtime.h>
#import "../../InstagramHeaders.h"
#import "SPKStrings.h"
#import "../../Utils.h"

// Three apply flows, depending on the build:
// - 410: tapping a theme in the picker applies it at once.
// - Flows that open IG's theme preview: its primary button applies the theme.
// - Newer builds, embedded in the customize chat sheet: tapping a theme only
//   selects it; the sheet's docked Apply button commits it.
// The confirmation sits on whichever step actually applies.

static const void *kSPKThemeSelectionPendingKey = &kSPKThemeSelectionPendingKey;

static BOOL SPKThemeConfirmEnabled(void) {
    return [SPKUtils getBoolPref:@"msgs_confirm_theme_change"];
}

static UIViewController *SPKCustomizeChatSheetForResponder(UIResponder *responder) {
    Class sheetClass = SPKCachedClass("_TtC31IGConsumerSubsDirectChatFontsUI40IGDirectCustomizeChatSheetViewController");
    if (!sheetClass)
        return nil;
    for (UIResponder *r = responder; r; r = r.nextResponder) {
        if ([r isKindOfClass:sheetClass])
            return (UIViewController *)r;
    }
    return nil;
}

static UIViewController *SPKCustomizeChatSheetForController(UIViewController *controller) {
    Class sheetClass = SPKCachedClass("_TtC31IGConsumerSubsDirectChatFontsUI40IGDirectCustomizeChatSheetViewController");
    if (!sheetClass)
        return nil;
    for (UIViewController *vc = controller; vc; vc = vc.parentViewController) {
        if ([vc isKindOfClass:sheetClass])
            return vc;
    }
    return controller.isViewLoaded ? SPKCustomizeChatSheetForResponder(controller.view) : nil;
}

// An embedded picker only stages the selection, so it confirms at the sheet's
// Apply instead. Builds without the customize chat sheet (410) apply on tap.
static BOOL SPKShouldConfirmThemePickerSelection(UIViewController *picker) {
    return SPKThemeConfirmEnabled() && !SPKCustomizeChatSheetForController(picker);
}

static void SPKShowThemeConfirmation(void (^apply)(void)) {
    [SPKUtils showConfirmation:apply
                         title:SPKL(@"MESSAGES_CHANGE_THEME_CONFIRM_CONFIRM_CHANGE_CHAT_THEME_TEXT")
                       message:SPKL(@"MESSAGES_CHANGE_THEME_CONFIRM_APPLY_THEME_CHAT_CONFIRMATION_MESSAGE")];
}

%group SPKChangeThemeConfirmHooks

%hook IGDirectThreadThemePickerViewController
- (void)themeNewPickerSectionController:(id)arg1 didSelectTheme:(id)arg2 atIndex:(NSInteger)arg3 {
    if (SPKShouldConfirmThemePickerSelection((UIViewController *)self)) {
        SPKLog(@"ThemeConfirm", @"Confirming theme selection in picker");
        SPKShowThemeConfirmation(^{
            %orig;
        });
    } else {
        %orig;
    }
}

- (void)themePickerSectionController:(id)arg1 didSelectThemeId:(id)arg2 {
    if (SPKShouldConfirmThemePickerSelection((UIViewController *)self)) {
        SPKLog(@"ThemeConfirm", @"Confirming theme selection in picker");
        SPKShowThemeConfirmation(^{
            %orig;
        });
    } else {
        %orig;
    }
}

// Embedded selection only stages the theme; remember it so the sheet's Apply
// asks first, while applying a font or typing change alone stays untouched.
- (void)applyHandler:(id)handler didSelectEmbeddedThemeWithId:(id)themeId {
    %orig;
    UIViewController *sheet = SPKCustomizeChatSheetForController((UIViewController *)self);
    if (sheet)
        objc_setAssociatedObject(sheet, kSPKThemeSelectionPendingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
%end

%hook IGDirectThreadThemeKitSwift.IGDirectThreadThemePreviewController
- (void)primaryButtonTapped {
    if (SPKThemeConfirmEnabled()) {
        SPKLog(@"ThemeConfirm", @"Confirming theme apply in preview");
        SPKShowThemeConfirmation(^{
            %orig;
        });
    } else {
        %orig;
    }
}
%end

%hook IGDSBottomButtonsView
- (void)_primaryButtonTapped:(id)sender {
    UIViewController *sheet = SPKThemeConfirmEnabled() ? SPKCustomizeChatSheetForResponder(self) : nil;
    if (!sheet || ![objc_getAssociatedObject(sheet, kSPKThemeSelectionPendingKey) boolValue]) {
        %orig;
        return;
    }

    SPKLog(@"ThemeConfirm", @"Confirming theme apply in customize chat sheet");
    __weak UIViewController *weakSheet = sheet;
    SPKShowThemeConfirmation(^{
        UIViewController *strongSheet = weakSheet;
        if (strongSheet)
            objc_setAssociatedObject(strongSheet, kSPKThemeSelectionPendingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        %orig;
    });
}
%end

%end

void SPKInstallChangeThemeConfirmHooksIfEnabled(void) {
    if (!SPKThemeConfirmEnabled())
        return;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        %init(SPKChangeThemeConfirmHooks);
    });
}
