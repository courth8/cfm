#import "IL2CPP.h"
#import "CFLog.h"
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <string.h>

typedef void *(*fn_domain_get)(void);
typedef void **(*fn_domain_get_assemblies)(void *domain, size_t *size);
typedef void *(*fn_assembly_get_image)(void *assembly);
typedef void *(*fn_class_from_name)(void *image, const char *ns, const char *name);
typedef void *(*fn_class_get_method_from_name)(void *klass, const char *name, int argc);
typedef void *(*fn_thread_attach)(void *domain);
typedef const char *(*fn_image_get_name)(void *image);
typedef void *(*fn_class_get_methods)(void *klass, void **iter);
typedef const char *(*fn_method_get_name)(void *method);
typedef int (*fn_method_get_param_count)(void *method);

static fn_domain_get g_domain_get;
static fn_domain_get_assemblies g_domain_get_assemblies;
static fn_assembly_get_image g_assembly_get_image;
static fn_class_from_name g_class_from_name;
static fn_class_get_method_from_name g_class_get_method_from_name;
static fn_thread_attach g_thread_attach;
static fn_image_get_name g_image_get_name;
static fn_class_get_methods g_class_get_methods;
static fn_method_get_name g_method_get_name;
static fn_method_get_param_count g_method_get_param_count;

static void *g_domain;
static BOOL g_ready;

static void *g_handles[10];
static int g_handleCount;

static void cf_collect_handles(void) {
    if (g_handleCount) return;
    void *mainHandle = dlopen(NULL, RTLD_NOW);
    if (mainHandle) g_handles[g_handleCount++] = mainHandle;

    const char *candidates[] = {
        "/Frameworks/UnityFramework.framework/UnityFramework",
        "@rpath/UnityFramework.framework/UnityFramework",
    };
    for (int i = 0; i < 2 && g_handleCount < 10; i++) {
        void *h = dlopen(candidates[i], RTLD_NOW);
        if (h) g_handles[g_handleCount++] = h;
    }

    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n && g_handleCount < 10; i++) {
        const char *path = _dyld_get_image_name(i);
        if (!path) continue;
        void *h = dlopen(path, RTLD_NOW);
        if (h) g_handles[g_handleCount++] = h;
    }
}

static void *cf_sym(const char *name) {
    cf_collect_handles();
    for (int i = 0; i < g_handleCount; i++) {
        void *p = dlsym(g_handles[i], name);
        if (p) return p;
    }
    return NULL;
}

// ---------------------------------------------------------------------
// Prova de prontidao SEM tocar no il2cpp.
// O crash de load vinha de chamar il2cpp_domain_get() antes do runtime do
// Unity existir. Aqui so olhamos coisas seguras: simbolo exportado + view
// do Unity ja presente na hierarquia de views do app.
// ---------------------------------------------------------------------

static BOOL cf_view_has_unity(UIView *v, int depth) {
    if (!v || depth > 16) return NO;
    NSString *cn = NSStringFromClass([v class]);
    NSString *ln = NSStringFromClass([[v layer] class]);
    if ([cn rangeOfString:@"Unity"].location != NSNotFound) return YES;
    if ([ln rangeOfString:@"Unity"].location != NSNotFound) return YES;
    for (UIView *sub in v.subviews) {
        if (cf_view_has_unity(sub, depth + 1)) return YES;
    }
    return NO;
}

static BOOL cf_unity_view_present(void) {
    if (![NSThread isMainThread]) return NO;
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return NO;
    for (UIScene *sc in app.connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)sc;
        if (ws.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ws.windows) {
            if (cf_view_has_unity(w, 0)) return YES;
        }
    }
    return NO;
}

BOOL IL2CPPSymbolsPresent(void) {
    if (g_ready) return YES;
    if (!cf_sym("il2cpp_domain_get")) return NO;
    if (!cf_sym("il2cpp_domain_get_assemblies")) return NO;
    if (!cf_sym("il2cpp_class_from_name")) return NO;
    return YES;
}

BOOL IL2CPPLooksReady(void) {
    if (g_ready) return YES;
    if (!IL2CPPSymbolsPresent()) return NO;
    return cf_unity_view_present();
}

BOOL IL2CPPInit(void) {
    if (g_ready) return YES;
    g_domain_get = (fn_domain_get)cf_sym("il2cpp_domain_get");
    g_domain_get_assemblies = (fn_domain_get_assemblies)cf_sym("il2cpp_domain_get_assemblies");
    g_assembly_get_image = (fn_assembly_get_image)cf_sym("il2cpp_assembly_get_image");
    g_class_from_name = (fn_class_from_name)cf_sym("il2cpp_class_from_name");
    g_class_get_method_from_name = (fn_class_get_method_from_name)cf_sym("il2cpp_class_get_method_from_name");
    g_thread_attach = (fn_thread_attach)cf_sym("il2cpp_thread_attach");
    g_image_get_name = (fn_image_get_name)cf_sym("il2cpp_image_get_name");
    g_class_get_methods = (fn_class_get_methods)cf_sym("il2cpp_class_get_methods");
    g_method_get_name = (fn_method_get_name)cf_sym("il2cpp_method_get_name");
    g_method_get_param_count = (fn_method_get_param_count)cf_sym("il2cpp_method_get_param_count");

    if (!g_domain_get || !g_domain_get_assemblies || !g_class_from_name) return NO;
    g_domain = g_domain_get();
    if (!g_domain) return NO;
    if (g_thread_attach) g_thread_attach(g_domain);
    g_ready = YES;
    return YES;
}

void *IL2CPPMethodPointer(void *methodInfo) {
    if (!methodInfo) return NULL;
    return *(void **)methodInfo;
}

static void *cf_klass_for(const char *ns, const char *cls, void **outImage) {
    if (!IL2CPPInit()) return NULL;
    size_t n = 0;
    void **assemblies = g_domain_get_assemblies(g_domain, &n);
    if (!assemblies) return NULL;
    for (size_t i = 0; i < n; i++) {
        void *img = g_assembly_get_image(assemblies[i]);
        if (!img) continue;
        void *k = g_class_from_name(img, ns, cls);
        if (k) {
            if (outImage) *outImage = img;
            return k;
        }
    }
    return NULL;
}

void *IL2CPPFindClass(const char *ns, const char *cls) {
    return cf_klass_for(ns, cls, NULL);
}

static void *cf_method_in_class(void *klass, const char *method, int argc) {
    if (!klass) return NULL;
    void *m = g_class_get_method_from_name ? g_class_get_method_from_name(klass, method, argc) : NULL;
    if (m) return m;
    if (!g_class_get_methods || !g_method_get_name) return NULL;
    void *iter = NULL;
    void *cand = NULL;
    int guard = 0;
    while (guard++ < 2000) {
        void *mm = g_class_get_methods(klass, &iter);
        if (!mm) break;
        const char *nm = g_method_get_name(mm);
        if (nm && strcmp(nm, method) == 0) {
            cand = mm;
            if (g_method_get_param_count && g_method_get_param_count(mm) == argc) return mm;
        }
    }
    return cand;
}

void *IL2CPPFindMethod(const char *ns, const char *cls, const char *method, int argc) {
    void *klass = cf_klass_for(ns, cls, NULL);
    if (!klass) {
        CFLog(@"classe %s::%s nao encontrada", ns ? ns : "", cls);
        return NULL;
    }
    void *m = cf_method_in_class(klass, method, argc);
    if (!m) CFLog(@"metodo %s(%d) nao encontrado em %s", method, argc, cls);
    return m;
}

NSString *IL2CPPListMethods(const char *ns, const char *cls) {
    if (!IL2CPPInit()) return @"il2cpp nao resolvido";
    void *klass = cf_klass_for(ns, cls, NULL);
    if (!klass) return [NSString stringWithFormat:@"classe %s nao encontrada", cls];
    NSMutableString *out = [NSMutableString string];
    void *iter = NULL;
    int guard = 0;
    while (guard++ < 1500) {
        void *m = g_class_get_methods ? g_class_get_methods(klass, &iter) : NULL;
        if (!m) break;
        const char *nm = g_method_get_name ? g_method_get_name(m) : "?";
        int argc = g_method_get_param_count ? g_method_get_param_count(m) : -1;
        [out appendFormat:@"%s / %d  ->  %p\n", nm, argc, IL2CPPMethodPointer(m)];
    }
    if (out.length == 0) [out appendString:@"(nenhum metodo listado)"];
    return out;
}

NSString *IL2CPPListImages(void) {
    if (!IL2CPPInit()) return @"il2cpp nao resolvido";
    size_t n = 0;
    void **assemblies = g_domain_get_assemblies(g_domain, &n);
    if (!assemblies) return @"nenhuma assembly";
    NSMutableString *out = [NSMutableString string];
    for (size_t i = 0; i < n && i < 400; i++) {
        void *img = g_assembly_get_image(assemblies[i]);
        const char *nm = (img && g_image_get_name) ? g_image_get_name(img) : "?";
        [out appendFormat:@"%s\n", nm];
    }
    return out;
}
