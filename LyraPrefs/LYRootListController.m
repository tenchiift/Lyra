#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <spawn.h>
#import <rootless.h>

static NSString *const kLYDomain = @"com.tenchii.lyra";
static NSString *const kLYNotify = @"com.tenchii.lyra/prefsChanged";

@interface LYRootListController : PSListController
@end

@implementation LYRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)resetAll {
    CFStringRef domain = (__bridge CFStringRef)kLYDomain;
    NSArray *keys = @[
        @"layout",
        @"showGridCard",
        @"gridCardAlpha",
        @"gridCardCornerRadius",
        @"gridCardPadding",
        @"labelFontSize",
        @"labelOffsetX",
        @"labelOffsetY",
        @"welcomeText"
    ];
    for (NSString *key in keys) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, domain);
    }
    CFPreferencesAppSynchronize(domain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kLYNotify, NULL, NULL, YES);
}

- (void)respring {
    pid_t pid;
    const char *args[] = { "killall", "-9", "SpringBoard", NULL };
    posix_spawn(&pid, ROOT_PATH("/usr/bin/killall"), NULL, NULL, (char *const *)args, NULL);
}

@end
