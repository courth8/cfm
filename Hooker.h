#import <Foundation/Foundation.h>

BOOL CFHookAvailable(void);
NSString *CFHookBackend(void);
BOOL CFHookInstall(void *target, void *replacement, void **origin);
