#import <Foundation/Foundation.h>

@interface CFSettings : NSObject
@property (nonatomic) BOOL godMode;
@property (nonatomic) BOOL infAmmo;
@property (nonatomic) BOOL noRecoil;
@property (nonatomic) BOOL speedHack;
@property (nonatomic) double speedMul;
+ (instancetype)shared;
- (void)load;
- (void)save;
@end
