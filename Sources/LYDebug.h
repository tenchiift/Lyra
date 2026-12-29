#pragma once

#import <Foundation/Foundation.h>

// Enabled automatically for non-FINALPACKAGE builds (see Makefile).
// Read on device: ssh root@<IP> "cat /tmp/lyra_debug.log"
#ifdef DEBUG_LOG
static inline void LYLog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static inline void LYLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);

    static dispatch_queue_t queue;
    static NSDateFormatter *df;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("com.tenchii.lyra.log", DISPATCH_QUEUE_SERIAL);
        df = [NSDateFormatter new];
        df.dateFormat = @"HH:mm:ss.SSS";
    });

    NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [df stringFromDate:[NSDate date]], msg];
    dispatch_async(queue, ^{
        NSString *path = @"/tmp/lyra_debug.log";
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (fh) {
            [fh seekToEndOfFile];
            [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        } else {
            [line writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:nil];
        }
    });
}
#else
#define LYLog(...) do {} while (0)
#endif
