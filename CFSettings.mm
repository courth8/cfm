#import "CFSettings.h"

static NSString *const kKey = @"cf_menu_settings_v1";

@implementation CFSettings

+ (instancetype)shared {
    static CFSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [CFSettings new];
        [s load];
    });
    return s;
}

- (void)load {
    self.speedMul = 1.5;
    NSDictionary *d = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kKey];
    if (!d) return;
    self.godMode   = [d[@"god"] boolValue];
    self.infAmmo   = [d[@"ammo"] boolValue];
    self.noRecoil  = [d[@"recoil"] boolValue];
    self.speedHack = [d[@"speed"] boolValue];
    double m = [d[@"speedMul"] doubleValue];
    if (m >= 1.0 && m <= 10.0) self.speedMul = m;
}

- (void)save {
    NSDictionary *d = @{
        @"god": @(self.godMode),
        @"ammo": @(self.infAmmo),
        @"recoil": @(self.noRecoil),
        @"speed": @(self.speedHack),
        @"speedMul": @(self.speedMul),
    };
    [[NSUserDefaults standardUserDefaults] setObject:d forKey:kKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

@end
