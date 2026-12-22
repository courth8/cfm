#import <Foundation/Foundation.h>

uintptr_t CFModuleBase(const char *name);
size_t CFModuleSize(const char *name);
uintptr_t CFMainBase(void);
uintptr_t CFAOBScan(uintptr_t start, size_t size, const char *pattern);
BOOL CFPatchBytes(uintptr_t addr, const uint8_t *bytes, size_t len);
BOOL CFReadBytes(uintptr_t addr, uint8_t *out, size_t len);
uintptr_t CFParseHex(const char *s);
NSString *CFHexString(uintptr_t addr, size_t len);
