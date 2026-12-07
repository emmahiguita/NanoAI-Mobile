/*
 * nanoshell_elf.c — Lectura de cabecera ELF (e_entry) y trampolín ARM64.
 *
 * Unifica la lectura de e_entry (antes duplicada entre _elf_entry_of y
 * nanoshell_worker_spawn_detached) y resuelve la base de carga mediante
 * dlinfo(RTLD_DI_LINKMAP) o dl_iterate_phdr().
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <link.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "nanoshell_elf.h"

#ifndef RTLD_DI_LINKMAP
#define RTLD_DI_LINKMAP 2
#endif
typedef int (*dlinfo_fn_t)(void* handle, int request, void* info);

struct _dl_iterate_ctx {
    const char* path;
    uintptr_t* base;
};

// Qué hace: lee el offset e_entry desde los primeros 64 bytes del archivo ELF.
// Retorna 0 si no es un ELF válido de 32/64 bits.
static uintptr_t _read_elf_entry_offset(const char* path) {
    if (!path || !path[0]) return 0;
    FILE* f = fopen(path, "rb");
    if (!f) return 0;

    unsigned char hdr[64];
    size_t got = fread(hdr, 1, sizeof(hdr), f);
    fclose(f);
    if (got < 0x20) return 0;
    if (hdr[0] != 0x7f || hdr[1] != 'E' || hdr[2] != 'L' || hdr[3] != 'F') return 0;

    uintptr_t e_entry = 0;
    if (hdr[4] == 2) {
        memcpy(&e_entry, hdr + 0x18, 8);
    } else {
        uint32_t e32 = 0;
        memcpy(&e32, hdr + 0x18, 4);
        e_entry = e32;
    }
    return e_entry;
}

// Qué hace: callback de dl_iterate_phdr que compara basename en límite de ruta.
static int _match_base(struct dl_phdr_info* info, size_t size, void* data) {
    (void)size;
    struct _dl_iterate_ctx* c = (struct _dl_iterate_ctx*)data;
    if (!info->dlpi_name || !info->dlpi_name[0]) return 0;

    const char* base_name = strrchr(c->path, '/');
    base_name = base_name ? base_name + 1 : c->path;

    const char* found = strstr(info->dlpi_name, base_name);
    if (found) {
        const char* after = found + strlen(base_name);
        if (*after == '\0' || *after == '/') {
            *c->base = (uintptr_t)info->dlpi_addr;
            return 1;
        }
    }
    return 0;
}

// Qué hace: resuelve la dirección real base + e_entry de un ELF cargado con dlopen.
void* nanoshell_resolve_elf_entry(void* handle, const char* path) {
    uintptr_t e_entry = _read_elf_entry_offset(path);
    if (!e_entry) return NULL;

    uintptr_t base = 0;
    if (handle) {
        struct link_map* lm = NULL;
        dlinfo_fn_t dlinfo_fn = (dlinfo_fn_t)dlsym(RTLD_DEFAULT, "dlinfo");
        if (dlinfo_fn && dlinfo_fn(handle, RTLD_DI_LINKMAP, &lm) == 0 &&
            lm && lm->l_addr) {
            base = (uintptr_t)lm->l_addr;
        }
    }

    if (!base) {
        struct _dl_iterate_ctx ctx = { path, &base };
        dl_iterate_phdr(_match_base, &ctx);
    }

    return base ? (void*)(base + e_entry) : NULL;
}

#if defined(__aarch64__)
// Qué hace: construye el stack inicial de proceso ARM64 para _start de bionic.
__attribute__((naked)) static void _start_trampoline_arm64(void) {
    __asm__ volatile(
        "mov x19, x0\n"
        "mov w20, w1\n"
        "mov x21, x2\n"
        "add w22, w20, #2\n"
        "lsl x22, x22, #3\n"
        "and x22, x22, #~15\n"
        "sub sp, sp, x22\n"
        "str w20, [sp]\n"
        "mov x0, x21\n"
        "add x1, sp, #8\n"
        "mov w2, w20\n"
        "cbz w2, 2f\n"
        "1:\n"
        "ldr x3, [x0], #8\n"
        "str x3, [x1], #8\n"
        "subs w2, w2, #1\n"
        "bne 1b\n"
        "2:\n"
        "add x3, sp, #8\n"
        "lsl x4, x20, #3\n"
        "add x3, x3, x4\n"
        "str xzr, [x3]\n"
        "str xzr, [x3, #8]\n"
        "mov x29, xzr\n"
        "br x19\n"
    );
}

int nanoshell_call_stack_entry(void* entry, int argc, char** argv) {
    typedef int (*fn_t)(void*, int, char**);
    ((fn_t)(uintptr_t)_start_trampoline_arm64)(entry, argc, argv);
    return 0; // no retorna: _start llama exit()
}
#endif
