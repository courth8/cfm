#import <Foundation/Foundation.h>

/// Resolve a API il2cpp_* (Unity). Retorna NO se o jogo nao usa IL2CPP.
/// ATENCAO: chama il2cpp_domain_get(). So pode rodar depois que o runtime do
/// Unity subiu - nunca no construtor da dylib.
BOOL IL2CPPInit(void);

/// Sonda SEGURA de prontidao: nao chama nenhuma funcao do il2cpp, so confere
/// se os simbolos existem e se o Unity ja montou a view dele na tela.
/// Serve pra decidir se ja pode chamar IL2CPPInit() sem derrubar o app.
/// Precisa ser chamada na main thread.
BOOL IL2CPPLooksReady(void);

/// So confere se os simbolos do il2cpp existem (mais fraco que LooksReady).
BOOL IL2CPPSymbolsPresent(void);

/// Ponteiro de funcao de um MethodInfo (primeiro campo da struct).
void *IL2CPPMethodPointer(void *methodInfo);

void *IL2CPPFindClass(const char *ns, const char *cls);
void *IL2CPPFindMethod(const char *ns, const char *cls, const char *method, int argc);
NSString *IL2CPPListMethods(const char *ns, const char *cls);
NSString *IL2CPPListImages(void);
