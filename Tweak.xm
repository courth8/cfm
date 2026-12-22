#import <UIKit/UIKit.h>
#import "CFMenu.h"
#import "Features.h"
#import "CFLog.h"

// Ponto de entrada da dylib.
// Roda igual injetada via Substrate (jailbreak) ou via TrollStore/ESign.
__attribute__((constructor))
static void cf_menu_init(void) {
    @autoreleasepool {
        CFLog(@"CFMenu carregado em %@", [[NSBundle mainBundle] bundleIdentifier]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [Features install];
            [[CFMenu shared] show];
        });
    }
}
