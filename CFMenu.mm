#import "CFMenu.h"
#import "CFSettings.h"
#import "CFLog.h"
#import "Features.h"
#import "Patcher.h"
#import "IL2CPP.h"
#import "Hooker.h"

static UIColor *cfBg(void)      { return [UIColor colorWithWhite:0.06 alpha:0.97]; }
static UIColor *cfCard(void)    { return [UIColor colorWithWhite:0.13 alpha:1.0]; }
static UIColor *cfAccent(void)  { return [UIColor colorWithRed:1.00 green:0.42 blue:0.12 alpha:1]; }
static UIColor *cfText(void)    { return [UIColor colorWithWhite:0.92 alpha:1]; }
static UIColor *cfDim(void)     { return [UIColor colorWithWhite:0.55 alpha:1]; }

// View que deixa o toque passar pro jogo quando nao acerta nada dela.
@interface CFPassView : UIView @end
@implementation CFPassView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    return (v == self) ? nil : v;
}
@end

@interface CFMenuController : UIViewController
@property (nonatomic, strong) UIWindow *win;
@property (nonatomic, strong) UIView *ball;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UITextView *logView;
@property (nonatomic, strong) UISegmentedControl *tabs;
@property (nonatomic) BOOL panelOpen;
@end

@implementation CFMenuController

#pragma mark - ciclo de vida

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    [self buildBall];
    [self buildPanel];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshLog:)
                                                 name:CFLogDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reraise:)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    [self refreshLog:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)reraise:(id)sender {
    if (self.win) [self.win makeKeyAndVisible];
}

#pragma mark - botao flutuante

- (void)buildBall {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    UIView *ball = [[UIView alloc] initWithFrame:CGRectMake(screen.width - 70, screen.height * 0.28, 56, 56)];
    ball.backgroundColor = [cfAccent() colorWithAlphaComponent:0.92];
    ball.layer.cornerRadius = 28;
    ball.layer.borderWidth = 1.5;
    ball.layer.borderColor = UIColor.whiteColor.CGColor;
    ball.layer.shadowColor = UIColor.blackColor.CGColor;
    ball.layer.shadowOpacity = 0.5;
    ball.layer.shadowRadius = 6;

    UILabel *lbl = [[UILabel alloc] initWithFrame:ball.bounds];
    lbl.text = @"CF";
    lbl.textColor = UIColor.whiteColor;
    lbl.font = [UIFont boldSystemFontOfSize:18];
    lbl.textAlignment = NSTextAlignmentCenter;
    [ball addSubview:lbl];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(togglePanel:)];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragBall:)];
    [ball addGestureRecognizer:tap];
    [ball addGestureRecognizer:pan];

    self.ball = ball;
    [self.view addSubview:ball];
}

- (void)dragBall:(UIPanGestureRecognizer *)g {
    CGPoint d = [g translationInView:self.view];
    CGPoint c = self.ball.center;
    self.ball.center = CGPointMake(c.x + d.x, c.y + d.y);
    [g setTranslation:CGPointZero inView:self.view];
    if (g.state == UIGestureRecognizerStateEnded) {
        CGSize s = [UIScreen mainScreen].bounds.size;
        CGFloat x = MIN(MAX(self.ball.center.x, 32), s.width - 32);
        CGFloat y = MIN(MAX(self.ball.center.y, 60), s.height - 60);
        [UIView animateWithDuration:0.2 animations:^{
            self.ball.center = CGPointMake(x, y);
        }];
        [self layoutPanel];
    }
}

- (void)togglePanel:(id)sender {
    self.panelOpen = !self.panelOpen;
    self.panel.hidden = !self.panelOpen;
    if (self.panelOpen) [self rebuild:nil];
}

#pragma mark - painel

- (void)buildPanel {
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGFloat w = MIN(340, screen.width - 24);
    CGFloat h = MIN(540, screen.height - 140);

    UIView *p = [[UIView alloc] initWithFrame:CGRectMake((screen.width - w) / 2, 100, w, h)];
    p.backgroundColor = cfBg();
    p.layer.cornerRadius = 16;
    p.layer.borderWidth = 1;
    p.layer.borderColor = [cfAccent() colorWithAlphaComponent:0.5].CGColor;
    p.layer.shadowColor = UIColor.blackColor.CGColor;
    p.layer.shadowOpacity = 0.6;
    p.layer.shadowRadius = 14;
    p.hidden = YES;
    p.clipsToBounds = YES;

    // barra de titulo (arrastavel)
    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    bar.backgroundColor = [cfAccent() colorWithAlphaComponent:0.18];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 0, w - 90, 44)];
    title.text = @"CF MENU  ·  v1.0";
    title.textColor = cfText();
    title.font = [UIFont boldSystemFontOfSize:15];
    [bar addSubview:title];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(w - 44, 4, 38, 36);
    [close setTitle:@"✕" forState:UIControlStateNormal];
    [close setTitleColor:cfDim() forState:UIControlStateNormal];
    close.titleLabel.font = [UIFont systemFontOfSize:17];
    [close addTarget:self action:@selector(togglePanel:) forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:close];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragPanel:)];
    [bar addGestureRecognizer:pan];
    [p addSubview:bar];

    // abas
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"MODS", @"MEMORIA", @"IL2CPP"]];
    tabs.frame = CGRectMake(12, 52, w - 24, 30);
    tabs.selectedSegmentIndex = 0;
    tabs.tintColor = cfAccent();
    [tabs addTarget:self action:@selector(rebuild:) forControlEvents:UIControlEventValueChanged];
    self.tabs = tabs;
    [p addSubview:tabs];

    // area rolavel de conteudo
    UIScrollView *sc = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 90, w, h - 90 - 96)];
    sc.alwaysBounceVertical = YES;
    sc.showsVerticalScrollIndicator = YES;
    self.scroll = sc;
    [p addSubview:sc];

    // console
    UITextView *log = [[UITextView alloc] initWithFrame:CGRectMake(10, h - 92, w - 20, 84)];
    log.backgroundColor = [UIColor colorWithWhite:0.02 alpha:1];
    log.textColor = [UIColor colorWithRed:0.45 green:0.95 blue:0.55 alpha:1];
    log.font = [UIFont fontWithName:@"Menlo" size:9] ?: [UIFont systemFontOfSize:9];
    log.editable = NO;
    log.layer.cornerRadius = 8;
    log.textContainerInset = UIEdgeInsetsMake(4, 4, 4, 4);
    self.logView = log;
    [p addSubview:log];

    self.panel = p;
    [self.view addSubview:p];
    [self layoutPanel];
}

- (void)dragPanel:(UIPanGestureRecognizer *)g {
    CGPoint d = [g translationInView:self.view];
    CGPoint c = self.panel.center;
    self.panel.center = CGPointMake(c.x + d.x, c.y + d.y);
    [g setTranslation:CGPointZero inView:self.view];
}

- (void)layoutPanel {
    CGSize s = [UIScreen mainScreen].bounds.size;
    CGSize ps = self.panel.bounds.size;
    CGFloat x = MIN(MAX(self.panel.center.x, ps.width / 2 + 6), s.width - ps.width / 2 - 6);
    CGFloat y = MIN(MAX(self.panel.center.y, ps.height / 2 + 30), s.height - ps.height / 2 - 10);
    self.panel.center = CGPointMake(x, y);
}

- (void)refreshLog:(NSNotification *)n {
    NSString *txt = CFLogDump();
    self.logView.text = txt.length ? txt : @"(sem logs)";
    if (txt.length) {
        [self.logView scrollRangeToVisible:NSMakeRange(txt.length - 1, 1)];
    }
}

#pragma mark - builders

- (UIView *)switchRow:(NSString *)title on:(BOOL)on action:(SEL)sel {
    UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 44)];
    row.backgroundColor = cfCard();
    row.layer.cornerRadius = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [row.heightAnchor constraintEqualToConstant:44].active = YES;

    UILabel *l = [[UILabel alloc] initWithFrame:CGRectZero];
    l.text = title;
    l.textColor = cfText();
    l.font = [UIFont systemFontOfSize:14];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:l];

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
    sw.onTintColor = cfAccent();
    sw.on = on;
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [sw addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];

    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],
        [l.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [l.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-8],
        [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],
        [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];
    return row;
}

- (UIView *)sliderRow:(NSString *)title value:(double)value min:(double)min max:(double)max action:(SEL)sel {
    UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 64)];
    row.backgroundColor = cfCard();
    row.layer.cornerRadius = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [row.heightAnchor constraintEqualToConstant:64].active = YES;

    UILabel *l = [[UILabel alloc] initWithFrame:CGRectZero];
    l.text = title;
    l.textColor = cfText();
    l.font = [UIFont systemFontOfSize:14];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:l];

    UILabel *val = [[UILabel alloc] initWithFrame:CGRectZero];
    val.tag = 99;
    val.text = [NSString stringWithFormat:@"%.1fx", value];
    val.textColor = cfAccent();
    val.textAlignment = NSTextAlignmentRight;
    val.font = [UIFont boldSystemFontOfSize:13];
    val.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:val];

    UISlider *s = [[UISlider alloc] initWithFrame:CGRectZero];
    s.minimumValue = min;
    s.maximumValue = max;
    s.value = value;
    s.minimumTrackTintColor = cfAccent();
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [s addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    [row addSubview:s];

    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],
        [l.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],
        [val.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],
        [val.centerYAnchor constraintEqualToAnchor:l.centerYAnchor],
        [val.leadingAnchor constraintGreaterThanOrEqualToAnchor:l.trailingAnchor constant:8],
        [s.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],
        [s.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],
        [s.topAnchor constraintEqualToAnchor:l.bottomAnchor constant:6],
    ]];
    return row;
}

- (UIView *)fieldRow:(NSString *)placeholder tag:(NSInteger)tag {
    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 0, 40)];
    tf.placeholder = placeholder;
    tf.tag = tag;
    tf.textColor = cfText();
    tf.backgroundColor = cfCard();
    tf.font = [UIFont fontWithName:@"Menlo" size:12] ?: [UIFont systemFontOfSize:12];
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.layer.cornerRadius = 10;
    tf.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 40)];
    tf.leftViewMode = UITextFieldViewModeAlways;
    tf.returnKeyType = UIReturnKeyDone;
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    [tf.heightAnchor constraintEqualToConstant:40].active = YES;
    return tf;
}

- (UIView *)buttonRow:(NSString *)title action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(0, 0, 0, 42);
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    b.backgroundColor = [cfAccent() colorWithAlphaComponent:0.85];
    b.layer.cornerRadius = 10;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b.heightAnchor constraintEqualToConstant:42].active = YES;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIView *)labelRow:(NSString *)text color:(UIColor *)color {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectZero];
    l.text = text;
    l.textColor = color;
    l.font = [UIFont systemFontOfSize:11];
    l.numberOfLines = 0;
    return l;
}

- (UITextField *)fieldWithTag:(NSInteger)tag {
    return (UITextField *)[self.panel viewWithTag:tag];
}

#pragma mark - conteudo por aba

- (void)rebuild:(id)sender {
    for (UIView *v in self.scroll.subviews) [v removeFromSuperview];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectMake(0, 0, self.scroll.bounds.size.width, 0)];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    stack.alignment = UIStackViewAlignmentFill;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.scroll.leadingAnchor constant:12],
        [stack.trailingAnchor constraintEqualToAnchor:self.scroll.trailingAnchor constant:-12],
        [stack.topAnchor constraintEqualToAnchor:self.scroll.topAnchor constant:8],
        [stack.bottomAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:-12],
    ]];

    CFSettings *s = [CFSettings shared];
    NSInteger tab = self.tabs.selectedSegmentIndex;

    if (tab == 0) {
        [stack addArrangedSubview:[self switchRow:@"God Mode" on:s.godMode action:@selector(godChanged:)]];
        [stack addArrangedSubview:[self switchRow:@"Munição infinita" on:s.infAmmo action:@selector(ammoChanged:)]];
        [stack addArrangedSubview:[self switchRow:@"Sem recuo" on:s.noRecoil action:@selector(recoilChanged:)]];
        [stack addArrangedSubview:[self switchRow:@"Speed hack" on:s.speedHack action:@selector(speedChanged:)]];
        [stack addArrangedSubview:[self sliderRow:@"Multiplicador" value:s.speedMul min:1.0 max:10.0 action:@selector(speedMulChanged:)]];
        [stack addArrangedSubview:[self labelRow:[NSString stringWithFormat:@"backend de hook: %@ | il2cpp: %@",
                                                CFHookBackend(), IL2CPPInit() ? @"ok" : @"não achado"]
                                        color:cfDim()]];
        for (NSString *line in [Features hookReport]) {
            [stack addArrangedSubview:[self labelRow:line color:cfDim()]];
        }
    } else if (tab == 1) {
        uintptr_t base = CFMainBase();
        uintptr_t counter = CFModuleBase("CounterFlame");
        [stack addArrangedSubview:[self labelRow:[NSString stringWithFormat:@"main base: 0x%lx\nCounterFlame: 0x%lx (size 0x%zx)",
                                              (unsigned long)base, (unsigned long)counter, CFModuleSize("CounterFlame")]
                                       color:cfDim()]];
        [stack addArrangedSubview:[self fieldRow:@"endereço (hex) ex: 0x104A2B3C0" tag:1001]];
        [stack addArrangedSubview:[self fieldRow:@"bytes ex: 1F 20 03 D5" tag:1002]];
        [stack addArrangedSubview:[self buttonRow:@"Aplicar patch" action:@selector(applyPatch:)]];
        [stack addArrangedSubview:[self buttonRow:@"Ler bytes do endereço" action:@selector(readPatch:)]];
        [stack addArrangedSubview:[self fieldRow:@"AOB ex: 1F 20 03 D5 ?? ?? 00 91" tag:1003]];
        [stack addArrangedSubview:[self fieldRow:@"módulo (vazio = main)" tag:1004]];
        [stack addArrangedSubview:[self buttonRow:@"Procurar AOB" action:@selector(scanAOB:)]];
    } else {
        [stack addArrangedSubview:[self labelRow:@"Digite a classe (servidor/namespace.Classe ou só Classe)" color:cfDim()]];
        [stack addArrangedSubview:[self fieldRow:@"ex: Player ou Game.Player" tag:2001]];
        [stack addArrangedSubview:[self buttonRow:@"Listar métodos" action:@selector(listMethods:)]];
        [stack addArrangedSubview:[self buttonRow:@"Listar assemblies" action:@selector(listImages:)]];
        [stack addArrangedSubview:[self fieldRow:@"método" tag:2002]];
        [stack addArrangedSubview:[self fieldRow:@"argc (nº de params)" tag:2003]];
        [stack addArrangedSubview:[self buttonRow:@"Buscar endereço do método" action:@selector(findMethod:)]];
    }

    [self refreshLog:nil];
}

#pragma mark - ações: mods

- (void)persist { [[CFSettings shared] save]; }

- (void)godChanged:(UISwitch *)sw     { [CFSettings shared].godMode = sw.isOn;   [self persist]; }
- (void)ammoChanged:(UISwitch *)sw    { [CFSettings shared].infAmmo = sw.isOn;   [self persist]; }
- (void)recoilChanged:(UISwitch *)sw  { [CFSettings shared].noRecoil = sw.isOn;  [self persist]; }
- (void)speedChanged:(UISwitch *)sw   { [CFSettings shared].speedHack = sw.isOn; [self persist]; }

- (void)speedMulChanged:(UISlider *)sl {
    [CFSettings shared].speedMul = sl.value;
    UILabel *val = (UILabel *)[self.panel viewWithTag:99];
    val.text = [NSString stringWithFormat:@"%.1fx", sl.value];
    [self persist];
}

#pragma mark - ações: memória

- (void)applyPatch:(id)sender {
    NSString *addrText = [self fieldWithTag:1001].text;
    NSString *byteText = [self fieldWithTag:1002].text;
    if (!addrText.length || !byteText.length) {
        CFLog(@"preenche endereço e bytes");
        return;
    }
    uintptr_t addr = CFParseHex(addrText.UTF8String);
    uint8_t bytes[256];
    size_t len = 0;
    NSString *clean = [[byteText stringByReplacingOccurrencesOfString:@"0x" withString:@""]
                        stringByReplacingOccurrencesOfString:@"," withString:@" "];
    for (NSString *tok in [clean componentsSeparatedByString:@" "]) {
        if (tok.length == 0) continue;
        if (len >= sizeof(bytes)) break;
        bytes[len++] = (uint8_t)strtoul(tok.UTF8String, NULL, 16);
    }
    if (!len) { CFLog(@"bytes inválidos"); return; }
    BOOL ok = CFPatchBytes(addr, bytes, len);
    CFLog(@"%@ patch 0x%lx (%zu bytes)", ok ? @"OK" : @"FALHOU", (unsigned long)addr, len);
}

- (void)readPatch:(id)sender {
    uintptr_t addr = CFParseHex([self fieldWithTag:1001].text.UTF8String);
    if (!addr) { CFLog(@"endereço inválido"); return; }
    CFLog(@"0x%lx: %@", (unsigned long)addr, CFHexString(addr, 16));
}

- (void)scanAOB:(id)sender {
    NSString *pat = [self fieldWithTag:1003].text;
    NSString *mod = [self fieldWithTag:1004].text;
    if (!pat.length) { CFLog(@"pattern vazio"); return; }

    uintptr_t base;
    size_t size;
    if (mod.length) {
        base = CFModuleBase(mod.UTF8String);
        size = CFModuleSize(mod.UTF8String);
    } else {
        base = CFMainBase();
        size = CFModuleSize("CounterFlame");
        if (!size) size = 0x6000000;
    }
    if (!base) { CFLog(@"módulo não encontrado"); return; }

    CFLog(@"procurando em 0x%lx (0x%zx bytes)...", (unsigned long)base, size);
    uintptr_t hit = CFAOBScan(base, size, pat.UTF8String);
    if (hit) CFLog(@"AOB encontrado em 0x%lx (offset 0x%lx)", (unsigned long)hit, (unsigned long)(hit - base));
    else CFLog(@"AOB não encontrado");
}

#pragma mark - ações: il2cpp

- (void)listMethods:(id)sender {
    NSString *cls = [self fieldWithTag:2001].text;
    if (!cls.length) { CFLog(@"digite a classe"); return; }

    NSString *ns = @"";
    NSString *name = cls;
    if ([cls containsString:@"."]) {
        NSRange dot = [cls rangeOfString:@"." options:NSBackwardsSearch];
        ns = [cls substringToIndex:dot.location];
        name = [cls substringFromIndex:dot.location + 1];
    }
    CFLog(@"--- métodos de %s::%s ---", ns.UTF8String, name.UTF8String);
    CFLog(@"%@", IL2CPPListMethods(ns.UTF8String, name.UTF8String));
}

- (void)listImages:(id)sender {
    CFLog(@"--- assemblies ---");
    CFLog(@"%@", IL2CPPListImages());
}

- (void)findMethod:(id)sender {
    NSString *cls = [self fieldWithTag:2001].text;
    NSString *m = [self fieldWithTag:2002].text;
    int argc = [self fieldWithTag:2003].text.intValue;
    if (!cls.length || !m.length) { CFLog(@"digite classe e método"); return; }

    NSString *ns = @"";
    NSString *name = cls;
    if ([cls containsString:@"."]) {
        NSRange dot = [cls rangeOfString:@"." options:NSBackwardsSearch];
        ns = [cls substringToIndex:dot.location];
        name = [cls substringFromIndex:dot.location + 1];
    }
    void *mi = IL2CPPFindMethod(ns.UTF8String, name.UTF8String, m.UTF8String, argc);
    if (mi) CFLog(@"%s::%s/%d -> MethodInfo %p, fn %p", ns.UTF8String, name.UTF8String, argc, mi, IL2CPPMethodPointer(mi));
    else CFLog(@"não encontrado");
}

@end

#pragma mark - CFMenu

@implementation CFMenu {
    CFMenuController *_vc;
    UIWindow *_window;
}

+ (instancetype)shared {
    static CFMenu *m;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        m = [CFMenu new];
    });
    return m;
}

- (void)show {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->_window) return;

        UIWindowScene *scene = nil;
        for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
            if ([s isKindOfClass:[UIWindowScene class]] &&
                s.activationState == UISceneActivationStateForegroundActive) {
                scene = (UIWindowScene *)s;
                break;
            }
        }
        if (!scene) {
            for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
                if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)s; break; }
            }
        }
        if (!scene) { CFLog(@"nenhuma window scene"); return; }

        CFMenuController *vc = [CFMenuController new];
        UIWindow *w = [[UIWindow alloc] initWithWindowScene:scene];
        w.frame = scene.coordinateSpace.bounds;
        w.windowLevel = UIWindowLevelAlert + 10;
        w.backgroundColor = UIColor.clearColor;
        w.rootViewController = vc;

        self->_vc = vc;
        self->_window = w;
        vc.win = w;
        [w makeKeyAndVisible];
        CFLog(@"menu exibido");
    });
}

@end
