#import "Features.h"
#import "CFSettings.h"
#import "CFLog.h"
#import "Hooker.h"
#import "IL2CPP.h"

// =====================================================================
//  CONFIG — DADOS REAIS DO COUNTERFLAME (dump.cs)
// =====================================================================
#define F_RECOIL_NS     ""
#define F_RECOIL_CLASS  "ArmsController"
#define F_RECOIL_METHOD "Fire"
#define F_RECOIL_ARGC   1

// =====================================================================
//  Hooks
// =====================================================================

// Em ARM64, o parâmetro bool chega no registrador W (32-bit). Usar int é mais seguro.
static void (*o_Fire)(void *self, int active, void *mi);
static void h_Fire(void *self, int active, void *mi) {
    if ([CFSettings shared].noRecoil && self) {
        *((float *)((uintptr_t)self + 0x110)) = 0.0f; // _recoilMult
        *((float *)((uintptr_t)self + 0x118)) = 0.0f; // _dispersionMult
        *((float *)((uintptr_t)self + 0x114)) = 1.0f; // _accuracyMult
    }
    if (o_Fire) o_Fire(self, active, mi);
}

static NSMutableArray<NSString *> *gReport;

static void cf_install_one(NSString *label, const char *ns, const char *cls,
                           const char *method, int argc,
                           void *replacement, void **origin) {
    void *mi = IL2CPPFindMethod(ns, cls, method, argc);
    if (!mi) {
        [gReport addObject:[NSString stringWithFormat:@"%@: metodo nao achado", label]];
        return;
    }
    void *fn = IL2CPPMethodPointer(mi);
    if (!fn) {
        [gReport addObject:[NSString stringWithFormat:@"%@: pointer null", label]];
        return;
    }
    BOOL ok = CFHookInstall(fn, replacement, origin);
    NSString *line = [NSString stringWithFormat:@"%@: %@ @ %p", label, ok ? @"HOOK OK" : @"FALHOU", fn];
    [gReport addObject:line];
    CFLog(@"%@", line);
}

@implementation Features

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gReport = [NSMutableArray array];
        CFLog(@"hook backend: %@", CFHookBackend());

       __block void (^tryInstall)(int) = nil;
__block __weak void (^weakTryInstall)(int) = nil;
weakTryInstall = tryInstall = ^(int attempt) {
            if (IL2CPPInit()) {
                CFLog(@"IL2CPP pronto na tentativa %d", attempt);
                cf_install_one(@"No Recoil (Fire)", F_RECOIL_NS, F_RECOIL_CLASS,
                               F_RECOIL_METHOD, F_RECOIL_ARGC,
                               (void *)h_Fire, (void **)&o_Fire);
                return;
            }
            if (attempt < 30) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
                               dispatch_get_main_queue(), ^{
                    void (^strong)(int) = weakTryInstall;
if (strong) strong(attempt + 1);
                });
            } else {
                CFLog(@"IL2CPP nao encontrado apos 30 tentativas");
                [gReport addObject:@"IL2CPP nao resolvido"];
            }
        };
        tryInstall(0);
    });
}

+ (NSArray<NSString *> *)hookReport {
    return gReport ?: @[];
}

@end
