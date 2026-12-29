#pragma once

#import <UIKit/UIKit.h>

@class SBRootIconListView;
@class SBRootFolderView;

// Lightweight home screen decorations (NO blur — buttery 60fps on iPhone 5s A7):
//  - Per-page solid translucent grid card (inside SBRootIconListView)
//  - Persistent sticky welcome label (inside SBRootFolderView, stays fixed when swiping pages,
//    implemented as a UIButton so tapping it directly ALWAYS opens the inline editor!)
@interface LYGridDecor : NSObject

+ (CGRect)iconBoundsForListView:(SBRootIconListView *)listView;

+ (void)updateCardForRootListView:(SBRootIconListView *)listView
                        pageIndex:(NSInteger)pageIndex;

+ (void)updateStickyLabelInFolderView:(SBRootFolderView *)folderView
                       anchorListView:(SBRootIconListView *)listView
                        forceReanchor:(BOOL)forceReanchor;

+ (void)setStickyLabelSearchHidden:(BOOL)hidden
                          progress:(CGFloat)progress
                      inFolderView:(SBRootFolderView *)folderView;

+ (void)removeForRootListView:(SBRootIconListView *)listView;

@end
