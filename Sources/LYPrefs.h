#pragma once

#import <Foundation/Foundation.h>
#import "LYConstants.h"

// Single source of truth for settings inside SpringBoard.
// Backed by cfprefsd (CFPreferences) so the Settings pane and the in-app editor
// stay in sync. Posts LY_PREFS_DID_CHANGE (NSNotificationCenter) after reload.
@interface LYPrefs : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly) BOOL enabled;
@property (nonatomic, readonly) BOOL layoutEnabled;

- (void)reload;

- (BOOL)boolForKey:(NSString *)key fallback:(BOOL)fallback;
- (double)doubleForKey:(NSString *)key fallback:(double)fallback;
- (NSString *)stringForKey:(NSString *)key fallback:(NSString *)fallback;
- (id)objectForKey:(NSString *)key;
- (void)setObject:(id)object forKey:(NSString *)key;
- (void)setObject:(id)object forKey:(NSString *)key persist:(BOOL)persist;
- (void)persistKey:(NSString *)key;

// Layout: value resolved as target -> global -> nil (nil = keep stock).
- (NSNumber *)layoutValueForKey:(NSString *)key target:(NSString *)target;
- (void)setLayoutValue:(NSNumber *)value forKey:(NSString *)key target:(NSString *)target;
- (void)setLayoutValue:(NSNumber *)value forKey:(NSString *)key target:(NSString *)target persist:(BOOL)persist;
- (void)resetLayoutForTarget:(NSString *)target;

// Page labels
- (NSString *)labelTextForPageIndex:(NSInteger)pageIndex;
- (void)setLabelText:(NSString *)text forPageIndex:(NSInteger)pageIndex;

@end
