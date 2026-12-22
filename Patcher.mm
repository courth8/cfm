#import "Patcher.h"
#import "CFLog.h"
#import <mach-o/dyld.h>
#import <mach/mach.h>
#import <mach/vm_page_size.h>
#import <libkern/OSCacheControl.h>
#import <string.h>
#import <stdlib.h>
#import <ctype.h>

static uintptr_t cf_image_header_matching(const char *needle, size_t *outIndex) {
    if (!needle) return 0;
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        if (strstr(name, needle)) {
            if (outIndex) *outIndex = i;
            return (uintptr_t)_dyld_get_image_header(i);
        }
    }
    return 0;
}

uintptr_t CFModuleBase(const char *name) {
    return cf_image_header_matching(name, NULL);
}

uintptr_t CFMainBase(void) {
    return (uintptr_t)_dyld_get_image_header(0);
}

size_t CFModuleSize(const char *name) {
    uintptr_t base = CFModuleBase(name);
    if (!base) return 0;
    const struct mach_header_64 *h = (const struct mach_header_64 *)base;
    uintptr_t cur = base + sizeof(struct mach_header_64);
    for (uint32_t i = 0; i < h->ncmds; i++) {
        struct load_command *lc = (struct load_command *)cur;
        if (lc->cmd == LC_SEGMENT_64) {
            struct segment_command_64 *seg = (struct segment_command_64 *)lc;
            if (strcmp(seg->segname, "__TEXT") == 0) return (size_t)seg->vmsize;
        }
        cur += lc->cmdsize;
    }
    return 0;
}

static size_t cf_parse_pattern(const char *pat, uint8_t *bytes, uint8_t *mask, size_t maxLen) {
    size_t n = 0;
    const char *p = pat;
    while (*p && n < maxLen) {
        while (*p == ' ' || *p == '\t') p++;
        if (!*p) break;
        if (*p == '?') {
            bytes[n] = 0x00;
            mask[n] = 0x00;
            n++;
            p++;
            if (*p == '?') p++;
            continue;
        }
        if (!isxdigit((unsigned char)p[0])) break;
        char b[3] = { p[0], 0, 0 };
        if (p[1] && isxdigit((unsigned char)p[1])) b[1] = p[1];
        bytes[n] = (uint8_t)strtoul(b, NULL, 16);
        mask[n] = 0xFF;
        n++;
        p += (p[1] && isxdigit((unsigned char)p[1])) ? 2 : 1;
    }
    return n;
}

uintptr_t CFAOBScan(uintptr_t start, size_t size, const char *pattern) {
    if (!start || !size || !pattern) return 0;
    uint8_t bytes[512], mask[512];
    size_t plen = cf_parse_pattern(pattern, bytes, mask, sizeof(bytes));
    if (plen == 0 || plen > size) return 0;

    const uint8_t *p = (const uint8_t *)start;
    size_t limit = size - plen;
    for (size_t i = 0; i <= limit; i++) {
        if (mask[0] == 0xFF) {
            const uint8_t *hit = (const uint8_t *)memchr(p + i, bytes[0], limit - i + 1);
            if (!hit) return 0;
            i = (size_t)(hit - p);
        }
        size_t j = 0;
        for (; j < plen; j++) {
            if (mask[j] && p[i + j] != bytes[j]) break;
        }
        if (j == plen) return start + i;
    }
    return 0;
}

static kern_return_t cf_make_writable(uintptr_t addr, size_t len, vm_prot_t prot) {
    uintptr_t pageSize = (uintptr_t)vm_page_size;
    uintptr_t page = addr & ~(pageSize - 1);
    size_t size = (size_t)(((addr + len) - page + pageSize - 1) & ~(pageSize - 1));
    kern_return_t kr = vm_protect(mach_task_self(), (vm_address_t)page, (vm_size_t)size,
                                  false, prot | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) {
        kr = vm_protect(mach_task_self(), (vm_address_t)page, (vm_size_t)size, false, prot);
    }
    return kr;
}

BOOL CFPatchBytes(uintptr_t addr, const uint8_t *bytes, size_t len) {
    if (!addr || !bytes || !len) return NO;
    kern_return_t kr = cf_make_writable(addr, len, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_EXECUTE);
    if (kr != KERN_SUCCESS) {
        CFLog(@"patch: vm_protect falhou (kr=%d)", kr);
        return NO;
    }
    memcpy((void *)addr, bytes, len);
    sys_icache_invalidate((void *)addr, len);
    cf_make_writable(addr, len, VM_PROT_READ | VM_PROT_EXECUTE);
    return YES;
}

BOOL CFReadBytes(uintptr_t addr, uint8_t *out, size_t len) {
    if (!addr || !out || !len) return NO;
    memcpy(out, (const void *)addr, len);
    return YES;
}

uintptr_t CFParseHex(const char *s) {
    if (!s) return 0;
    while (*s == ' ' || *s == '\t') s++;
    return (uintptr_t)strtoull(s, NULL, 16);
}

NSString *CFHexString(uintptr_t addr, size_t len) {
    if (!addr) return @"(null)";
    NSMutableString *out = [NSMutableString string];
    const uint8_t *p = (const uint8_t *)addr;
    for (size_t i = 0; i < len; i++) {
        [out appendFormat:@"%02X ", p[i]];
    }
    return out;
}
