#pragma once

#import <UIKit/UIKit.h>

@interface LYEditorOverlay : UIView

@property (nonatomic, readonly, getter=isVisible) BOOL visible;
@property (nonatomic, copy) void (^onLiveUpdate)(void);
@property (nonatomic, copy) void (^onRespringRequest)(void);

+ (instancetype)shared;

- (void)toggleInView:(UIView *)hostView currentPageIndex:(NSInteger)pageIndex;
- (void)showInView:(UIView *)hostView currentPageIndex:(NSInteger)pageIndex;
- (void)dismiss;

@end
