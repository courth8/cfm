#import "Hooker.h"
#import "CFLog.h"
#import <dlfcn.h>

#if __has_include("dobby.h")
#include "dobby.h"
#define CF_HAS_DOBBY 1
#endif

typedef int (*MSHookFunctionFn)(void *symbol, void *replace, void **result);
static MSHookFunctionFn gMSHook;
static dispatch_once_t gOnce;

static void cf_resolve(void) {
    dispatch_once(&gOnce, ^{
        gMSHook = (MSHookFunctionFn)dlsym(RTLD_DEFAULT, "MSHookFunction");
        if (!gMSHook) {
            void *h = dlopen("/usr/lib/libsubstrate.dylib", RTLD_NOW);
            if (!h) h = dlopen("/usr/lib/libellekit.dylib", RTLD_NOW);
            if (h) gMSHook = (MSHookFunctionFn)dlsym(h, "MSHookFunction");
        }
    });
}

BOOL CFHookAvailable(void) {
#ifdef CF_HAS_DOBBY
    return YES;
#else
    cf_resolve();
    return gMSHook != NULL;
#endif
}

NSString *CFHookBackend(void) {
#ifdef CF_HAS_DOBBY
    return @"Dobby (inline)";
#else
    cf_resolve();
    return gMSHook ? @"Substrate (MSHookFunction)" : @"nenhum";
#endif
}

BOOL CFHookInstall(void *target, void *replacement, void **origin) {
    if (!target || !replacement) return NO;
#ifdef CF_HAS_DOBBY
    if (DobbyHook(target, replacement, origin) == 0) return YES;
    CFLog(@"DobbyHook falhou em %p", target);
#endif
    cf_resolve();
    if (gMSHook) {
        gMSHook(target, replacement, origin);
        return YES;
    }
    CFLog(@"sem backend de hook para %p", target);
    return NO;
}
