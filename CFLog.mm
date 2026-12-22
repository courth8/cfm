#import "CFLog.h"
#import <stdarg.h>

NSString *const CFLogDidChangeNotification = @"CFLogDidChangeNotification";

static NSMutableString *gLog;
static NSLock *gLock;

static void cf_state_init(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gLog = [NSMutableString new];
        gLock = [NSLock new];
    });
}

static void cf_log_append(NSString *line) {
    cf_state_init();
    [gLock lock];
    if (gLog.length > 80000) [gLog deleteCharactersInRange:NSMakeRange(0, 30000)];
    [gLog appendFormat:@"%@\n", line];
    [gLock unlock];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:CFLogDidChangeNotification object:nil];
    });
}

void CFLog(NSString *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSLog(@"[CFMenu] %@", s);
    cf_log_append(s);
}

NSString *CFLogDump(void) {
    cf_state_init();
    [gLock lock];
    NSString *copy = [gLog copy];
    [gLock unlock];
    return copy ?: @"";
}

void CFLogClear(void) {
    cf_state_init();
    [gLock lock];
    [gLog setString:@""];
    [gLock unlock];
}
