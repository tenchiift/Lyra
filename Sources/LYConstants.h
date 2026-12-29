#pragma once

#define LY_DOMAIN               @"com.tenchii.lyra"
#define LY_PREFS_CHANGED_DARWIN "com.tenchii.lyra/prefsChanged"
#define LY_PREFS_DID_CHANGE     @"LYPrefsDidChangeNotification"

// Top-level pref keys
#define LYKeyEnabled            @"enabled"
#define LYKeyLayoutEnabled      @"layoutEnabled"
#define LYKeyLayout             @"layout"   // NSDictionary<target, NSDictionary<layoutKey, NSNumber>>

// Editor keys
#define LYKeyDisableTapGesture  @"disableTapGesture"

// Page label keys
#define LYKeyShowWelcome        @"showWelcome"
#define LYKeyWelcomeText        @"welcomeText"
#define LYKeyShowPageLabels     @"showPageLabels"
#define LYKeyPageLabelTexts     @"pageLabelTexts" // NSDictionary<@"page.N", NSString *>
#define LYKeyLabelFontSize      @"labelFontSize"
#define LYKeyLabelBold          @"labelBold"
#define LYKeyLabelShadow        @"labelShadow"
#define LYKeyLabelOffsetX       @"labelOffsetX"
#define LYKeyLabelOffsetY       @"labelOffsetY"
#define LYDefaultWelcomeText    @"WhatsUp ?"

// Lightweight grid card keys (solid translucent fill — no blur for 60fps on iPhone 5s)
#define LYKeyShowGridCard       @"showGridCard"
#define LYKeyGridCardDark       @"gridCardDark"
#define LYKeyGridCardAlpha      @"gridCardAlpha"
#define LYKeyGridCardRadius     @"gridCardCornerRadius"
#define LYKeyGridCardPadding    @"gridCardPadding"

// Layout targets
#define LYTargetGlobal          @"global"
#define LYTargetDock            @"dock"
#define LYTargetFolder          @"folder"
#define LYTargetPage(i)         ([NSString stringWithFormat:@"page.%ld", (long)(i)])

// Layout keys (per target)
#define LYLRows                 @"rows"
#define LYLColumns              @"columns"
#define LYLSpacingX             @"spacingX"
#define LYLSpacingY             @"spacingY"
#define LYLInsetTop             @"insetTop"
#define LYLInsetBottom          @"insetBottom"
#define LYLInsetLeft            @"insetLeft"
#define LYLInsetRight           @"insetRight"
#define LYLOffsetX              @"offsetX"
#define LYLOffsetY              @"offsetY"
#define LYLIconScale            @"iconScale"
#define LYLIconAlpha            @"iconAlpha"
