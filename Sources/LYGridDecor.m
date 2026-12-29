#import "LYGridDecor.h"
#import "LYConstants.h"
#import "LYPrefs.h"
#import "LYHeaders.h"
#import "LYEditorOverlay.h"
#import <objc/runtime.h>

static const void *kLYCardViewKey    = &kLYCardViewKey;
static const void *kLYStickyLabelKey = &kLYStickyLabelKey;
static const void *kLYLabelProxyKey  = &kLYLabelProxyKey;
static const void *kLYAnchorPointKey = &kLYAnchorPointKey;
static const void *kLYSearchAlphaKey = &kLYSearchAlphaKey;

@interface LYStickyLabelProxy : NSObject
@property (nonatomic, weak) UIButton *button;
@property (nonatomic, weak) SBRootFolderView *folderView;
- (void)handleTap:(id)sender;
@end

static UIViewController *LYTopPresenterForView(UIView *view) {
    UIResponder *r = view;
    while (r) {
        if ([r isKindOfClass:[UIViewController class]]) {
            UIViewController *vc = (UIViewController *)r;
            while (vc.presentedViewController) vc = vc.presentedViewController;
            return vc;
        }
        r = [r nextResponder];
    }
    UIWindow *win = view.window ?: [UIApplication sharedApplication].keyWindow;
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

@implementation LYStickyLabelProxy

- (void)handleTap:(id)sender {
    UIButton *btn = self.button;
    if (!btn) return;
    UIViewController *presenter = LYTopPresenterForView(btn);
    if (!presenter) return;

    LYPrefs *prefs = [LYPrefs shared];
    NSString *current = [prefs labelTextForPageIndex:0];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Edit Text"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = current;
        tf.placeholder = LYDefaultWelcomeText;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
        tf.returnKeyType = UIReturnKeyDone;
    }];

    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [prefs setLabelText:nil forPageIndex:0];
        [[NSNotificationCenter defaultCenter] postNotificationName:LY_PREFS_DID_CHANGE object:prefs];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *text = alert.textFields.firstObject.text ?: @"";
        [prefs setLabelText:text forPageIndex:0];
        [[NSNotificationCenter defaultCenter] postNotificationName:LY_PREFS_DID_CHANGE object:prefs];
    }]];

    [presenter presentViewController:alert animated:YES completion:nil];
}

@end

@implementation LYGridDecor

+ (CGRect)iconBoundsForListView:(SBRootIconListView *)listView {
    if (!listView) return CGRectNull;
    Class iconCls = NSClassFromString(@"SBIconView");
    CGRect unionRect = CGRectNull;
    for (UIView *sub in listView.subviews) {
        if (![sub isKindOfClass:iconCls] || sub.hidden || sub.alpha <= 0.01) continue;
        CGRect f = sub.frame;
        if (CGRectIsEmpty(f)) continue;
        unionRect = CGRectIsNull(unionRect) ? f : CGRectUnion(unionRect, f);
    }
    return unionRect;
}

+ (void)updateCardForRootListView:(SBRootIconListView *)listView
                        pageIndex:(NSInteger)pageIndex {
    (void)pageIndex;
    if (!listView || !listView.superview) return;
    if ([listView isKindOfClass:NSClassFromString(@"SBDockIconListView")]) return;

    LYPrefs *prefs = [LYPrefs shared];
    if (!prefs.enabled) {
        [self removeForRootListView:listView];
        return;
    }

    CGRect iconRect = [self iconBoundsForListView:listView];
    BOOL hasIcons = !CGRectIsNull(iconRect) && !CGRectIsEmpty(iconRect);

    BOOL showCard = [prefs boolForKey:LYKeyShowGridCard fallback:NO] && hasIcons;
    UIView *card = objc_getAssociatedObject(listView, kLYCardViewKey);
    if (showCard) {
        if (!card) {
            card = [UIView new];
            card.userInteractionEnabled = NO;
            card.layer.masksToBounds = YES;
            objc_setAssociatedObject(listView, kLYCardViewKey, card, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (card.superview != listView) {
            [listView insertSubview:card atIndex:0];
        } else {
            [listView sendSubviewToBack:card];
        }

        CGFloat pad    = [prefs doubleForKey:LYKeyGridCardPadding fallback:10.0];
        CGFloat radius = [prefs doubleForKey:LYKeyGridCardRadius  fallback:18.0];
        CGFloat alpha  = [prefs doubleForKey:LYKeyGridCardAlpha   fallback:0.32];
        BOOL dark      = [prefs boolForKey:LYKeyGridCardDark      fallback:YES];
        if (alpha < 0.0) alpha = 0.0;
        if (alpha > 0.95) alpha = 0.95;

        card.hidden = NO;
        card.backgroundColor = dark
            ? [UIColor colorWithWhite:0.06 alpha:alpha]
            : [UIColor colorWithWhite:0.96 alpha:alpha];
        card.layer.cornerRadius = radius;
        card.layer.borderWidth = 0.5;
        card.layer.borderColor = dark
            ? [UIColor colorWithWhite:1.0 alpha:MIN(0.14, alpha * 0.45)].CGColor
            : [UIColor colorWithWhite:0.0 alpha:MIN(0.12, alpha * 0.35)].CGColor;
        card.frame = CGRectInset(iconRect, -pad, -pad);
    } else if (card) {
        card.hidden = YES;
    }
}

// Persistent sticky welcome label mounted on SBRootFolderView (never scrolls away on swipe!).
// Uses a UIButton so direct taps always fire reliably above SBIconScrollView.
+ (void)updateStickyLabelInFolderView:(SBRootFolderView *)folderView
                       anchorListView:(SBRootIconListView *)listView
                        forceReanchor:(BOOL)forceReanchor {
    if (!folderView || !folderView.window) return;
    LYPrefs *prefs = [LYPrefs shared];

    BOOL show = prefs.enabled && (
        [prefs boolForKey:LYKeyShowWelcome fallback:YES] ||
        [prefs boolForKey:LYKeyShowPageLabels fallback:NO]
    );

    UIButton *btn = objc_getAssociatedObject(folderView, kLYStickyLabelKey);
    if (!show) {
        if (btn) btn.hidden = YES;
        return;
    }

    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        btn.titleLabel.numberOfLines = 1;
        btn.titleLabel.adjustsFontSizeToFitWidth = YES;
        btn.titleLabel.minimumScaleFactor = 0.65;
        btn.backgroundColor = [UIColor clearColor];

        LYStickyLabelProxy *proxy = [LYStickyLabelProxy new];
        proxy.button = btn;
        proxy.folderView = folderView;
        [btn addTarget:proxy action:@selector(handleTap:) forControlEvents:UIControlEventTouchUpInside];

        objc_setAssociatedObject(btn, kLYLabelProxyKey, proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(folderView, kLYStickyLabelKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    if (btn.superview != folderView) {
        [folderView addSubview:btn];
    }

    // Layer label right ABOVE the icon scroll container (index 0 UIView),
    // but BELOW _SBRootFolderLayoutWrapperView (Today View) and Spotlight overlay.
    Class wrapperCls = NSClassFromString(@"_SBRootFolderLayoutWrapperView");
    UIView *wrapper = nil;
    for (UIView *sub in folderView.subviews) {
        if ([sub isKindOfClass:wrapperCls]) {
            wrapper = sub;
            break;
        }
    }
    if (wrapper) {
        [folderView insertSubview:btn belowSubview:wrapper];
    } else if (folderView.subviews.count > 0) {
        [folderView insertSubview:btn aboveSubview:folderView.subviews.firstObject];
    }

    // Hide cleanly when on Today View (pageState != 0) or transitioning to it
    BOOL onTodayPage = NO;
    if ([folderView respondsToSelector:@selector(pageState)]) {
        if ([folderView pageState] != 0) onTodayPage = YES;
    }
    if ([folderView respondsToSelector:@selector(destinationPageState)]) {
        if ([folderView destinationPageState] > 0) onTodayPage = YES;
    }

    // Self-heal: if Spotlight view is no longer actively visible on screen,
    // make sure searchAlpha resets to 1.0 so the label can never get stuck hidden.
    NSNumber *searchAlphaVal = objc_getAssociatedObject(folderView, kLYSearchAlphaKey);
    CGFloat searchAlpha = searchAlphaVal ? [searchAlphaVal doubleValue] : 1.0;
    if (searchAlpha < 0.99 && [folderView respondsToSelector:@selector(spotlightViewController)]) {
        UIViewController *svc = [folderView spotlightViewController];
        if (!svc || !svc.isViewLoaded || !svc.view.window || svc.view.hidden || svc.view.alpha <= 0.01) {
            searchAlpha = 1.0;
            objc_setAssociatedObject(folderView, kLYSearchAlphaKey, @(1.0), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }

    CGFloat fontSize = [prefs doubleForKey:LYKeyLabelFontSize fallback:18.0];
    if (fontSize < 10.0) fontSize = 10.0;
    if (fontSize > 36.0) fontSize = 36.0;
    BOOL bold   = [prefs boolForKey:LYKeyLabelBold fallback:YES];
    BOOL shadow = [prefs boolForKey:LYKeyLabelShadow fallback:YES];
    CGFloat ox  = [prefs doubleForKey:LYKeyLabelOffsetX fallback:0.0];
    CGFloat oy  = [prefs doubleForKey:LYKeyLabelOffsetY fallback:0.0];

    NSString *text = [prefs labelTextForPageIndex:0];
    UIFont *font = bold
        ? [UIFont systemFontOfSize:fontSize weight:UIFontWeightSemibold]
        : [UIFont systemFontOfSize:fontSize weight:UIFontWeightRegular];

    btn.hidden = onTodayPage;
    btn.alpha = searchAlpha;
    btn.userInteractionEnabled = (!onTodayPage && searchAlpha > 0.25);
    [btn setTitle:text forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = font;

    if (shadow) {
        btn.titleLabel.layer.shadowColor = [UIColor blackColor].CGColor;
        btn.titleLabel.layer.shadowOpacity = 0.45;
        btn.titleLabel.layer.shadowRadius = 4.0;
        btn.titleLabel.layer.shadowOffset = CGSizeMake(0, 1.5);
    } else {
        btn.titleLabel.layer.shadowOpacity = 0.0;
    }

    // Use a cached anchor point so swiping pages (or Cylinder transforms) NEVER
    // jitter the sticky label vertically. Recompute only on explicit layout/pref
    // updates or before we have a valid anchor.
    BOOL showCard = [prefs boolForKey:LYKeyShowGridCard fallback:NO];
    CGFloat cardTopPad = showCard ? [prefs doubleForKey:LYKeyGridCardPadding fallback:10.0] : 0.0;

    NSValue *cachedVal = objc_getAssociatedObject(folderView, kLYAnchorPointKey);
    CGPoint anchor = cachedVal ? [cachedVal CGPointValue] : CGPointMake(18.0, 66.0);

    BOOL canMeasure = listView && listView.window == folderView.window
        && CGAffineTransformIsIdentity(listView.transform)
        && CGRectGetWidth(listView.bounds) > 100.0
        && CGRectGetHeight(listView.bounds) > 100.0;

    if ((forceReanchor || !cachedVal) && canMeasure) {
        CGRect iconRect = [self iconBoundsForListView:listView];
        if (!CGRectIsNull(iconRect) && !CGRectIsEmpty(iconRect)) {
            CGRect inFolder = [listView convertRect:iconRect toView:folderView];
            CGFloat localX = CGRectGetMinX(iconRect);
            CGFloat newX = (localX >= 4.0 && localX < CGRectGetWidth(folderView.bounds) * 0.6) ? localX : anchor.x;
            CGFloat newY = CGRectGetMinY(inFolder) - cardTopPad;
            // Guard against wild mid-transition coordinates
            if (newY >= 10.0 && newY <= CGRectGetHeight(folderView.bounds) * 0.75) {
                anchor = CGPointMake(newX, newY);
                objc_setAssociatedObject(folderView, kLYAnchorPointKey, [NSValue valueWithCGPoint:anchor], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }

    CGFloat anchorX = anchor.x;
    CGFloat anchorY = anchor.y;

    CGFloat maxW = MAX(100.0, CGRectGetWidth(folderView.bounds) - anchorX - 16.0);
    CGSize fit = [text sizeWithAttributes:@{ NSFontAttributeName: font }];
    CGFloat w = MIN(MAX(fit.width + 12.0, 64.0), maxW);
    CGFloat h = MAX(fit.height + 8.0, 32.0); // generous tap target!

    CGFloat topSafe = 22.0;
    if (@available(iOS 11.0, *)) {
        topSafe = MAX(22.0, folderView.safeAreaInsets.top + 2.0);
    }
    CGFloat y = anchorY - 8.0 - h + oy;
    if (y < topSafe && oy == 0.0) y = topSafe;

    btn.frame = CGRectMake(anchorX + ox, y, w, h);
}

+ (void)setStickyLabelSearchHidden:(BOOL)hidden
                          progress:(CGFloat)progress
                      inFolderView:(SBRootFolderView *)folderView {
    if (!folderView) return;
    CGFloat alpha = hidden ? 0.0 : MAX(0.0, MIN(1.0, 1.0 - progress * 2.5));
    objc_setAssociatedObject(folderView, kLYSearchAlphaKey, @(alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIButton *btn = objc_getAssociatedObject(folderView, kLYStickyLabelKey);
    if (!btn) return;
    btn.alpha = alpha;
    btn.userInteractionEnabled = (alpha > 0.25);
}

+ (void)removeForRootListView:(SBRootIconListView *)listView {
    UIView *card = objc_getAssociatedObject(listView, kLYCardViewKey);
    [card removeFromSuperview];
    objc_setAssociatedObject(listView, kLYCardViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

@end
