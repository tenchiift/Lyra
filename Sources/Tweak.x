#import "LYHeaders.h"
#import "LYPrefs.h"
#import "LYDebug.h"
#import "LYGridDecor.h"
#import "LYEditorOverlay.h"
#import <objc/runtime.h>
#import <spawn.h>
#import <rootless.h>

void LYRunDiagnostics(void);

static const void *kLYTripleTapKey = &kLYTripleTapKey;
static __weak SBRootFolderView *gRootFolderView = nil;

// Weak registry of active list views so preference changes apply live without respringing.
static NSHashTable<SBIconListView *> *LYLiveListViews(void) {
    static NSHashTable<SBIconListView *> *table;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static void LYRegisterListView(SBIconListView *lv) {
    if (!lv) return;
    [LYLiveListViews() addObject:lv];
}

static NSInteger LYPageIndexForListView(SBIconListView *lv) {
    if (!lv || ![lv respondsToSelector:@selector(model)]) return -1;
    SBIconListModel *model = [lv model];
    SBFolder *folder = [model respondsToSelector:@selector(folder)] ? [model folder] : nil;
    if (folder && [folder respondsToSelector:@selector(indexOfList:)]) {
        NSUInteger idx = [folder indexOfList:model];
        if (idx != NSNotFound && idx < 64) return (NSInteger)idx;
    }
    return -1;
}

static SBRootIconListView *LYAnchorListViewForFolder(SBRootFolderView *fv) {
    if (!fv) return nil;
    if ([fv respondsToSelector:@selector(currentIconListView)]) {
        SBIconListView *cur = [fv currentIconListView];
        if ([cur class] == %c(SBRootIconListView)) return (SBRootIconListView *)cur;
    }
    for (SBIconListView *lv in [LYLiveListViews() allObjects]) {
        if ([lv class] == %c(SBRootIconListView) && lv.window == fv.window) {
            return (SBRootIconListView *)lv;
        }
    }
    return nil;
}

static void LYUpdateDecorForListView(SBIconListView *lv) {
    if ([lv class] == %c(SBRootIconListView)) {
        NSInteger pageIdx = LYPageIndexForListView(lv);
        if (pageIdx >= 0) {
            [LYGridDecor updateCardForRootListView:(SBRootIconListView *)lv pageIndex:pageIdx];
        }
        SBRootFolderView *fv = gRootFolderView;
        if (fv && fv.window == lv.window) {
            [LYGridDecor updateStickyLabelInFolderView:fv anchorListView:LYAnchorListViewForFolder(fv) ?: (SBRootIconListView *)lv forceReanchor:NO];
        }
    }
}

static void LYRelayoutAllListViews(void) {
    NSArray<SBIconListView *> *views = [[LYLiveListViews() allObjects] copy];
    for (SBIconListView *lv in views) {
        if ([lv respondsToSelector:@selector(setIconsNeedLayout)]) {
            [lv setIconsNeedLayout];
        }
        [lv layoutIconsNow];
    }
    if (gRootFolderView) {
        [LYGridDecor updateStickyLabelInFolderView:gRootFolderView anchorListView:LYAnchorListViewForFolder(gRootFolderView) forceReanchor:YES];
    }
    LYLog(@"[layout] relaid out %lu list views", (unsigned long)views.count);
}

static void LYDoRespring(void) {
    pid_t pid;
    const char *args[] = { "killall", "-9", "SpringBoard", NULL };
    posix_spawn(&pid, ROOT_PATH("/usr/bin/killall"), NULL, NULL, (char *const *)args, NULL);
}

static BOOL LYLayoutActive(void) {
    LYPrefs *p = [LYPrefs shared];
    return p.enabled && p.layoutEnabled;
}

static NSString *LYTargetForListView(SBIconListView *lv) {
    if (!lv) return LYTargetGlobal;
    if ([lv isKindOfClass:%c(SBDockIconListView)])   return LYTargetDock;
    if ([lv isKindOfClass:%c(SBFolderIconListView)]) return LYTargetFolder;
    if ([lv isKindOfClass:%c(SBRootIconListView)]) {
        NSInteger pageIdx = LYPageIndexForListView(lv);
        if (pageIdx >= 0) return LYTargetPage(pageIdx);
    }
    return LYTargetGlobal;
}

static inline NSUInteger LYClampGrid(NSNumber *val, NSUInteger fallback, NSUInteger minVal, NSUInteger maxVal) {
    if (!val) return fallback;
    NSInteger v = [val integerValue];
    if (v < (NSInteger)minVal) return minVal;
    if (v > (NSInteger)maxVal) return maxVal;
    return (NSUInteger)v;
}

static void LYApplyIconStyle(SBIconListView *lv, id iconViewObj) {
    if (!LYLayoutActive()) return;
    if (![iconViewObj isKindOfClass:%c(SBIconView)]) return;
    SBIconView *iconView = (SBIconView *)iconViewObj;
    NSString *target = LYTargetForListView(lv);
    LYPrefs *prefs = [LYPrefs shared];

    NSNumber *scaleNum = [prefs layoutValueForKey:LYLIconScale target:target];
    if (scaleNum && [iconView respondsToSelector:@selector(setIconContentScale:)]) {
        double s = [scaleNum doubleValue];
        if (s < 0.3) s = 0.3;
        if (s > 2.0) s = 2.0;
        [iconView setIconContentScale:s];
    }

    NSNumber *alphaNum = [prefs layoutValueForKey:LYLIconAlpha target:target];
    if (alphaNum) {
        double a = [alphaNum doubleValue];
        if (a < 0.0) a = 0.0;
        if (a > 1.0) a = 1.0;
        if ([iconView respondsToSelector:@selector(setIconImageAndAccessoryAlpha:)]) {
            [iconView setIconImageAndAccessoryAlpha:a];
        }
        if ([iconView respondsToSelector:@selector(setIconLabelAlpha:)]) {
            [iconView setIconLabelAlpha:a];
        }
    }
}

static CGPoint LYApplyOffset(CGPoint orig, NSString *target) {
    if (!LYLayoutActive()) return orig;
    LYPrefs *prefs = [LYPrefs shared];
    NSNumber *ox = [prefs layoutValueForKey:LYLOffsetX target:target];
    NSNumber *oy = [prefs layoutValueForKey:LYLOffsetY target:target];
    NSNumber *il = [prefs layoutValueForKey:LYLInsetLeft target:target];
    NSNumber *ir = [prefs layoutValueForKey:LYLInsetRight target:target];
    if (ox) orig.x += [ox doubleValue];
    if (oy) orig.y += [oy doubleValue];
    if (il && ir) orig.x += ([il doubleValue] - [ir doubleValue]) * 0.5;
    return orig;
}

static CGFloat LYOverrideSideInset(CGFloat orig, NSString *target) {
    if (!LYLayoutActive()) return orig;
    LYPrefs *prefs = [LYPrefs shared];
    NSNumber *il = [prefs layoutValueForKey:LYLInsetLeft target:target];
    NSNumber *ir = [prefs layoutValueForKey:LYLInsetRight target:target];
    if (il && ir) return ([il doubleValue] + [ir doubleValue]) * 0.5;
    if (il) return [il doubleValue];
    if (ir) return [ir doubleValue];
    return orig;
}

// Triple-tap gesture proxy (ignores taps on icons or inside the editor/label)
@interface LYEditorGestureProxy : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) SBRootFolderView *folderView;
- (void)handleTripleTap:(UITapGestureRecognizer *)gr;
@end

@implementation LYEditorGestureProxy

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    if ([[LYPrefs shared] boolForKey:LYKeyDisableTapGesture fallback:NO]) return NO;
    UIView *v = touch.view;
    Class iconCls = NSClassFromString(@"SBIconView");
    while (v) {
        if ([v isKindOfClass:iconCls]) return NO;
        if ([v isKindOfClass:[LYEditorOverlay class]]) return NO;
        if ([v isKindOfClass:[UIButton class]]) return NO;
        v = v.superview;
    }
    return YES;
}

- (void)handleTripleTap:(UITapGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateEnded) return;
    SBRootFolderView *fv = self.folderView;
    if (!fv) return;
    if ([[LYPrefs shared] boolForKey:LYKeyDisableTapGesture fallback:NO]) return;

    NSInteger pageIdx = 0;
    if ([fv respondsToSelector:@selector(currentPageIndex)]) {
        pageIdx = [fv currentPageIndex];
        if (pageIdx < 0) pageIdx = 0;
    }

    LYEditorOverlay *editor = [LYEditorOverlay shared];
    editor.onLiveUpdate = ^{
        LYRelayoutAllListViews();
    };
    editor.onRespringRequest = ^{
        LYDoRespring();
    };
    [editor toggleInView:fv currentPageIndex:pageIdx];
    LYLog(@"[editor] triple-tap toggled on page %ld (visible=%d)", (long)pageIdx, editor.visible);
}

@end

// ---------------------------------------------------------------------------
// %group iOS12 — verified against iOS 12.5.8 runtime dump (iPhone 5s)
// ---------------------------------------------------------------------------
%group iOS12

%hook SBRootFolderView

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    gRootFolderView = self;
    [LYGridDecor updateStickyLabelInFolderView:self anchorListView:LYAnchorListViewForFolder(self) forceReanchor:NO];
    if (objc_getAssociatedObject(self, kLYTripleTapKey)) return;

    LYEditorGestureProxy *proxy = [LYEditorGestureProxy new];
    proxy.folderView = self;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:proxy action:@selector(handleTripleTap:)];
    tap.numberOfTapsRequired = 3;
    tap.cancelsTouchesInView = NO;
    tap.delegate = proxy;
    [self addGestureRecognizer:tap];
    objc_setAssociatedObject(self, kLYTripleTapKey, proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    LYLog(@"[editor] attached triple-tap gesture to SBRootFolderView %p", self);
}

- (void)_layoutSubviews {
    %orig;
    gRootFolderView = self;
    [LYGridDecor updateStickyLabelInFolderView:self anchorListView:LYAnchorListViewForFolder(self) forceReanchor:NO];
}

- (void)setPageState:(long long)state {
    %orig;
    if (state == 0) {
        [UIView animateWithDuration:0.18 animations:^{
            [LYGridDecor setStickyLabelSearchHidden:NO progress:0.0 inFolderView:self];
        }];
    }
    [LYGridDecor updateStickyLabelInFolderView:self anchorListView:LYAnchorListViewForFolder(self) forceReanchor:NO];
}

- (void)endPageStateTransitionSuccessfully:(BOOL)success {
    %orig;
    if ([self respondsToSelector:@selector(pageState)] && [self pageState] == 0) {
        [UIView animateWithDuration:0.18 animations:^{
            [LYGridDecor setStickyLabelSearchHidden:NO progress:0.0 inFolderView:self];
        }];
    }
    [LYGridDecor updateStickyLabelInFolderView:self anchorListView:LYAnchorListViewForFolder(self) forceReanchor:NO];
}

%end

// Hide sticky welcome label cleanly while Spotlight search overlay is on screen
%hook SBHomeScreenSpotlightViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (gRootFolderView) {
        [UIView animateWithDuration:0.15 animations:^{
            [LYGridDecor setStickyLabelSearchHidden:YES progress:1.0 inFolderView:gRootFolderView];
        }];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    if (gRootFolderView) {
        [UIView animateWithDuration:0.18 animations:^{
            [LYGridDecor setStickyLabelSearchHidden:NO progress:0.0 inFolderView:gRootFolderView];
        }];
    }
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    if (gRootFolderView) {
        [LYGridDecor setStickyLabelSearchHidden:NO progress:0.0 inFolderView:gRootFolderView];
    }
}

%end

%hook SBIconListView

- (void)layoutIconsNow {
    %orig;
    LYRegisterListView(self);
    if (LYLayoutActive()) {
        for (UIView *sub in self.subviews) {
            if ([sub isKindOfClass:%c(SBIconView)]) {
                LYApplyIconStyle(self, sub);
            }
        }
    }
    LYUpdateDecorForListView(self);
}

%end

// NOTE: On iOS 12, SBDockIconListView inherits from SBRootIconListView!
// Always guard class hooks with `self == %c(SBRootIconListView)` and instance
// hooks with `![self isKindOfClass:%c(SBDockIconListView)]`.
%hook SBRootIconListView

+ (NSUInteger)iconRowsForInterfaceOrientation:(long long)orientation {
    NSUInteger orig = %orig;
    if (self != %c(SBRootIconListView) || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLRows target:LYTargetGlobal];
    return LYClampGrid(v, orig, 1, 12);
}

+ (NSUInteger)iconColumnsForInterfaceOrientation:(long long)orientation {
    NSUInteger orig = %orig;
    if (self != %c(SBRootIconListView) || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLColumns target:LYTargetGlobal];
    return LYClampGrid(v, orig, 1, 10);
}

+ (NSUInteger)maxIcons {
    NSUInteger orig = %orig;
    if (self != %c(SBRootIconListView) || !LYLayoutActive()) return orig;
    NSNumber *r = [[LYPrefs shared] layoutValueForKey:LYLRows target:LYTargetGlobal];
    NSNumber *c = [[LYPrefs shared] layoutValueForKey:LYLColumns target:LYTargetGlobal];
    if (!r && !c) return orig;
    NSUInteger rows = r ? LYClampGrid(r, 5, 1, 12) : [self iconRowsForInterfaceOrientation:1];
    NSUInteger cols = c ? LYClampGrid(c, 4, 1, 10) : [self iconColumnsForInterfaceOrientation:1];
    return rows * cols;
}

- (CGFloat)topIconInset {
    CGFloat orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetTop target:LYTargetForListView(self)];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)bottomIconInset {
    CGFloat orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetBottom target:LYTargetForListView(self)];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)sideIconInset {
    CGFloat orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    return LYOverrideSideInset(orig, LYTargetForListView(self));
}

- (CGFloat)verticalIconPadding {
    CGFloat orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLSpacingY target:LYTargetForListView(self)];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)horizontalIconPadding {
    CGFloat orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLSpacingX target:LYTargetForListView(self)];
    return v ? [v doubleValue] : orig;
}

- (CGPoint)originForIconAtCoordinate:(SBIconCoordinate)coord {
    CGPoint orig = %orig;
    if ([self isKindOfClass:%c(SBDockIconListView)] || !LYLayoutActive()) return orig;
    return LYApplyOffset(orig, LYTargetForListView(self));
}

%end // SBRootIconListView

%hook SBDockIconListView

+ (NSUInteger)iconColumnsForInterfaceOrientation:(long long)orientation {
    NSUInteger orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLColumns target:LYTargetDock];
    return LYClampGrid(v, orig, 1, 8);
}

+ (NSUInteger)maxIcons {
    NSUInteger orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLColumns target:LYTargetDock];
    return v ? LYClampGrid(v, orig, 1, 8) : orig;
}

- (CGFloat)topIconInset {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetTop target:LYTargetDock];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)bottomIconInset {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetBottom target:LYTargetDock];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)sideIconInset {
    return LYOverrideSideInset(%orig, LYTargetDock);
}

- (CGFloat)spacing {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLSpacingX target:LYTargetDock];
    return v ? [v doubleValue] : orig;
}

- (CGPoint)originForIconAtCoordinate:(SBIconCoordinate)coord numberOfIcons:(NSUInteger)count {
    return LYApplyOffset(%orig, LYTargetDock);
}

%end // SBDockIconListView

%hook SBFolderIconListView

+ (NSUInteger)iconColumnsForInterfaceOrientation:(long long)orientation {
    NSUInteger orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLColumns target:LYTargetFolder];
    return LYClampGrid(v, orig, 1, 8);
}

+ (NSUInteger)maxVisibleIconRowsInterfaceOrientation:(long long)orientation {
    NSUInteger orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLRows target:LYTargetFolder];
    return LYClampGrid(v, orig, 1, 10);
}

- (CGFloat)topIconInset {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetTop target:LYTargetFolder];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)bottomIconInset {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLInsetBottom target:LYTargetFolder];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)sideIconInset {
    return LYOverrideSideInset(%orig, LYTargetFolder);
}

- (CGFloat)verticalIconPadding {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLSpacingY target:LYTargetFolder];
    return v ? [v doubleValue] : orig;
}

- (CGFloat)horizontalIconPadding {
    CGFloat orig = %orig;
    if (!LYLayoutActive()) return orig;
    NSNumber *v = [[LYPrefs shared] layoutValueForKey:LYLSpacingX target:LYTargetFolder];
    return v ? [v doubleValue] : orig;
}

- (CGPoint)originForIconAtCoordinate:(SBIconCoordinate)coord {
    return LYApplyOffset(%orig, LYTargetFolder);
}

%end // SBFolderIconListView

%end // iOS12

// ---------------------------------------------------------------------------
// %group iOS13Plus — placeholder for M6 (GridLayoutConfiguration backend)
// ---------------------------------------------------------------------------
%group iOS13Plus
%end

%ctor {
    if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"]) return;

    LYPrefs *prefs = [LYPrefs shared];
    [prefs reload];

    [[NSNotificationCenter defaultCenter] addObserverForName:LY_PREFS_DID_CHANGE
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        LYRelayoutAllListViews();
    }];

    NSOperatingSystemVersion v = [[NSProcessInfo processInfo] operatingSystemVersion];
    LYLog(@"=== Lyra 0.3.0 loaded — iOS %ld.%ld.%ld enabled=%d layout=%d ===",
          (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion,
          prefs.enabled, prefs.layoutEnabled);

    if (!prefs.enabled) return;

    if (v.majorVersion >= 13) {
        %init(iOS13Plus);
    } else {
        %init(iOS12);
    }
}
