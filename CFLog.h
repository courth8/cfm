#import <Foundation/Foundation.h>

extern NSString *const CFLogDidChangeNotification;

void CFLog(NSString *fmt, ...);
NSString *CFLogDump(void);
void CFLogClear(void);
