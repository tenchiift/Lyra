#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import "LYDebug.h"

// Debug-only: dump the real SpringBoard API on this device + which dylib owns
// each IMP right now (reveals other tweaks such as Cuboid / FloatingDock hooking
// the same selectors). Nothing here ships in FINALPACKAGE builds.

#ifdef DEBUG_LOG

static NSString *LYImageForIMP(IMP imp) {
    Dl_info info;
    if (imp && dladdr((const void *)imp, &info) && info.dli_fname) {
        return [@(info.dli_fname) lastPathComponent];
    }
    return @"?";
}

static void LYDumpMethods(Class cls, BOOL meta, NSRegularExpression *filter) {
    unsigned int count = 0;
    Method *list = class_copyMethodList(meta ? object_getClass(cls) : cls, &count);
    NSMutableArray *lines = [NSMutableArray new];
    for (unsigned int i = 0; i < count; i++) {
        NSString *sel = NSStringFromSelector(method_getName(list[i]));
        if (filter && ![filter firstMatchInString:sel options:0 range:NSMakeRange(0, sel.length)]) continue;
        NSString *img = LYImageForIMP(method_getImplementation(list[i]));
        BOOL foreign = ![img isEqualToString:@"SpringBoard"] && ![img hasPrefix:@"SpringBoard"];
        [lines addObject:[NSString stringWithFormat:@"  %@%@ %s%@",
                          meta ? @"+" : @"-", sel, method_getTypeEncoding(list[i]),
                          foreign ? [NSString stringWithFormat:@"   <<< %@", img] : @""]];
    }
    free(list);
    [lines sortUsingSelector:@selector(compare:)];
    for (NSString *l in lines) LYLog(@"%@", l);
}

static void LYDumpClass(NSString *name, NSRegularExpression *filter) {
    Class cls = NSClassFromString(name);
    if (!cls) { LYLog(@"[dump] %@: (missing)", name); return; }

    NSMutableArray *chain = [NSMutableArray new];
    for (Class c = cls; c; c = class_getSuperclass(c)) [chain addObject:NSStringFromClass(c)];
    LYLog(@"[dump] ===== %@ : %@", name, [chain componentsJoinedByString:@" > "]);
    LYDumpMethods(cls, YES, filter);
    LYDumpMethods(cls, NO, filter);
}

void LYRunDiagnostics(void) {
    NSRegularExpression *layout = [NSRegularExpression
        regularExpressionWithPattern:@"(?i)(row|column|inset|padding|max|origin|center|coordinate|layout|spacing|scale|alignment|grid|size|insets|frame)"
        options:0 error:nil];

    NSArray *listViews = @[ @"SBIconListView", @"SBRootIconListView", @"SBDockIconListView",
                            @"SBFloatingDockIconListView", @"SBDockSuggestionsIconListView",
                            @"SBFolderIconListView" ];
    for (NSString *n in listViews) LYDumpClass(n, layout);

    // Models: capacity decides whether extra rows/cols actually get filled
    for (NSString *n in @[ @"SBIconListModel", @"SBFolder", @"SBRootFolder" ]) LYDumpClass(n, nil);

    // Icon view: scale/alpha/label/badge hooks for later milestones
    LYDumpClass(@"SBIconView", [NSRegularExpression
        regularExpressionWithPattern:@"(?i)(label|badge|scale|alpha|iconImage|accessory|size)" options:0 error:nil]);

    // Page dots + dock background
    LYDumpClass(@"SBIconScrollView", nil);
    LYDumpClass(@"SBRootFolderView", [NSRegularExpression
        regularExpressionWithPattern:@"(?i)(page|dock|control|list|scroll|inset|frame|layout)" options:0 error:nil]);

    LYLog(@"[dump] ===== done");
}

#else
void LYRunDiagnostics(void) {}
#endif
