#pragma once

#import <UIKit/UIKit.h>

typedef struct SBIconCoordinate {
    NSInteger row;
    NSInteger col;
} SBIconCoordinate;

@interface SBFolder : NSObject
- (NSUInteger)indexOfList:(id)list;
@end

@interface SBIconListModel : NSObject
- (SBFolder *)folder;
@end

@interface SBIconView : UIView
- (double)iconContentScale;
- (void)setIconContentScale:(double)scale;
- (void)setIconImageAndAccessoryAlpha:(double)alpha;
- (void)setIconLabelAlpha:(double)alpha;
@end

// ---- SpringBoard private API (iOS 12 layout backend) ----
// Verified against iOS 12.5.8 runtime dump on iPhone 5s.

@interface SBIconListView : UIView
+ (NSUInteger)iconRowsForInterfaceOrientation:(long long)orientation;
+ (NSUInteger)iconColumnsForInterfaceOrientation:(long long)orientation;
+ (NSUInteger)maxVisibleIconRowsInterfaceOrientation:(long long)orientation;
+ (NSUInteger)maxIcons;
- (SBIconListModel *)model;
- (NSUInteger)iconRowsForCurrentOrientation;
- (NSUInteger)iconColumnsForCurrentOrientation;
- (CGFloat)sideIconInset;
- (CGFloat)topIconInset;
- (CGFloat)bottomIconInset;
- (CGFloat)verticalIconPadding;
- (CGFloat)horizontalIconPadding;
- (CGPoint)originForIconAtCoordinate:(SBIconCoordinate)coord;
- (void)setIconsNeedLayout;
- (void)layoutIconsNow;
- (void)_layoutIcon:(id)icon atIndex:(NSUInteger)index options:(NSUInteger)options;
@end

@interface SBRootIconListView : SBIconListView
@end

@interface SBDockIconListView : SBRootIconListView
- (UIEdgeInsets)layoutInsets;
- (CGFloat)spacing;
- (CGPoint)originForIconAtCoordinate:(SBIconCoordinate)coord numberOfIcons:(NSUInteger)count;
@end

@interface SBFolderIconListView : SBIconListView
@end

@interface SBRootFolderView : UIView
- (NSInteger)currentPageIndex;
- (SBIconListView *)currentIconListView;
- (long long)pageState;
- (long long)destinationPageState;
- (id)spotlightViewController;
@end
