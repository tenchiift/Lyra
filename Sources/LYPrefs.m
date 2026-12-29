#import "LYPrefs.h"
#import "LYDebug.h"

static void LYPrefsChangedCallback(CFNotificationCenterRef center, void *observer,
                                   CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[LYPrefs shared] reload];
}

@implementation LYPrefs {
    NSDictionary *_store;
    BOOL _isWriting;
}

+ (instancetype)shared {
    static LYPrefs *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [self new]; });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _store = @{};
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
                                        LYPrefsChangedCallback, CFSTR(LY_PREFS_CHANGED_DARWIN),
                                        NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    }
    return self;
}

#pragma mark - Load / save

- (void)reload {
    if (_isWriting) return; // ignore our own echo
    CFStringRef domain = (__bridge CFStringRef)LY_DOMAIN;
    CFPreferencesAppSynchronize(domain);
    CFArrayRef keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSDictionary *dict = @{};
    if (keys) {
        CFDictionaryRef values = CFPreferencesCopyMultiple(keys, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (values) dict = CFBridgingRelease(values);
        CFRelease(keys);
    }
    _store = [dict copy];
    LYLog(@"[prefs] reloaded %lu keys", (unsigned long)_store.count);
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:LY_PREFS_DID_CHANGE object:self];
    });
}

- (void)persistKey:(NSString *)key value:(id)value {
    CFStringRef domain = (__bridge CFStringRef)LY_DOMAIN;
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, domain);
    CFPreferencesAppSynchronize(domain);
    _isWriting = YES;
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR(LY_PREFS_CHANGED_DARWIN), NULL, NULL, YES);
    _isWriting = NO;
}

- (void)persistKey:(NSString *)key {
    [self persistKey:key value:_store[key]];
}

#pragma mark - Generic accessors

- (BOOL)enabled       { return [self boolForKey:LYKeyEnabled fallback:YES]; }
- (BOOL)layoutEnabled { return [self boolForKey:LYKeyLayoutEnabled fallback:YES]; }

- (id)objectForKey:(NSString *)key { return _store[key]; }

- (BOOL)boolForKey:(NSString *)key fallback:(BOOL)fallback {
    id v = _store[key];
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : fallback;
}

- (double)doubleForKey:(NSString *)key fallback:(double)fallback {
    id v = _store[key];
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : fallback;
}

- (NSString *)stringForKey:(NSString *)key fallback:(NSString *)fallback {
    id v = _store[key];
    if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) {
        return (NSString *)v;
    }
    return fallback;
}

- (void)setObject:(id)object forKey:(NSString *)key {
    [self setObject:object forKey:key persist:YES];
}

- (void)setObject:(id)object forKey:(NSString *)key persist:(BOOL)persist {
    NSMutableDictionary *m = [_store mutableCopy];
    if (object) m[key] = object; else [m removeObjectForKey:key];
    _store = [m copy];
    if (persist) {
        [self persistKey:key value:object];
    }
}

#pragma mark - Layout

- (NSDictionary *)layoutDict {
    id d = _store[LYKeyLayout];
    return [d isKindOfClass:[NSDictionary class]] ? d : @{};
}

- (NSNumber *)layoutValueForKey:(NSString *)key target:(NSString *)target {
    NSDictionary *layout = [self layoutDict];
    NSNumber *v = [layout[target] isKindOfClass:[NSDictionary class]] ? layout[target][key] : nil;
    if (!v && ![target isEqualToString:LYTargetGlobal]
        && ![target isEqualToString:LYTargetDock] && ![target isEqualToString:LYTargetFolder]) {
        // pages inherit from global; dock & folder are independent
        id g = layout[LYTargetGlobal];
        v = [g isKindOfClass:[NSDictionary class]] ? g[key] : nil;
    }
    return [v isKindOfClass:[NSNumber class]] ? v : nil;
}

- (void)setLayoutValue:(NSNumber *)value forKey:(NSString *)key target:(NSString *)target {
    [self setLayoutValue:value forKey:key target:target persist:YES];
}

- (void)setLayoutValue:(NSNumber *)value forKey:(NSString *)key target:(NSString *)target persist:(BOOL)persist {
    NSMutableDictionary *layout = [[self layoutDict] mutableCopy];
    NSMutableDictionary *t = [layout[target] isKindOfClass:[NSDictionary class]] ? [layout[target] mutableCopy] : [NSMutableDictionary new];
    if (value) t[key] = value; else [t removeObjectForKey:key];
    layout[target] = t;
    [self setObject:layout forKey:LYKeyLayout persist:persist];
}

- (void)resetLayoutForTarget:(NSString *)target {
    NSMutableDictionary *layout = [[self layoutDict] mutableCopy];
    [layout removeObjectForKey:target];
    [self setObject:layout forKey:LYKeyLayout persist:YES];
}

#pragma mark - Page labels

- (NSString *)labelTextForPageIndex:(NSInteger)pageIndex {
    if (pageIndex == 0) {
        return [self stringForKey:LYKeyWelcomeText fallback:LYDefaultWelcomeText];
    }
    id dict = _store[LYKeyPageLabelTexts];
    if ([dict isKindOfClass:[NSDictionary class]]) {
        id val = dict[LYTargetPage(pageIndex)];
        if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) {
            return (NSString *)val;
        }
    }
    return [NSString stringWithFormat:@"Page %ld", (long)(pageIndex + 1)];
}

- (void)setLabelText:(NSString *)text forPageIndex:(NSInteger)pageIndex {
    if (pageIndex == 0) {
        [self setObject:text forKey:LYKeyWelcomeText persist:YES];
        return;
    }
    id existing = _store[LYKeyPageLabelTexts];
    NSMutableDictionary *m = [existing isKindOfClass:[NSDictionary class]] ? [existing mutableCopy] : [NSMutableDictionary new];
    NSString *key = LYTargetPage(pageIndex);
    if (text && text.length > 0) {
        m[key] = text;
    } else {
        [m removeObjectForKey:key];
    }
    [self setObject:m forKey:LYKeyPageLabelTexts persist:YES];
}

@end
