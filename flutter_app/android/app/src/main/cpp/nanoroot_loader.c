/*
 * nanoroot_loader.c — Intercepts de popen() y dlopen() para libnanoroot.so.
 *
 * Reescribe prefijos Termux y el wrapper sh de xkbcomp en cadenas pasadas
 * a popen(), y redirige rutas absolutas de plugins/loaders en dlopen().
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>

#include "nanoroot_path.h"
#include "nanoroot_state.h"

static FILE* (*real_popen)(const char*, const char*) = NULL;
static void* (*real_dlopen)(const char*, int) = NULL;

// Qué hace: reescribe prefijos Termux y sustituye usr/bin/xkbcomp por usr/xkbcomp.real.
// Por qué: Xvnc invoca xkbcomp vía popen() con rutas Termux hardcodeadas; el wrapper
// shell falla por SELinux y solo el ELF real arranca vía linker64.
FILE* popen(const char* command, const char* type) {
    LOAD_SYM(popen);
    if (!command) return real_popen(command, type);

    char rewritten[4096];
    if (!nanoroot_rewrite_termux_refs(command, rewritten, sizeof(rewritten))) {
        return real_popen(command, type);
    }

    const char* hit = strstr(rewritten, "usr/bin/xkbcomp");
    if (hit) {
        char final_cmd[4096];
        size_t before = (size_t)(hit - rewritten);
        size_t after = before + strlen("usr/bin/xkbcomp");
        size_t repl_len = strlen("usr/xkbcomp.real");
        if (before + repl_len + (strlen(rewritten) - after) < sizeof(final_cmd)) {
            memcpy(final_cmd, rewritten, before);
            memcpy(final_cmd + before, "usr/xkbcomp.real", repl_len);
            strcpy(final_cmd + before + repl_len, rewritten + after);
            return real_popen(final_cmd, type);
        }
    }
    return real_popen(rewritten, type);
}

// Qué hace: redirige rutas absolutas en dlopen() (loaders de imlib2, módulos GIO).
// Por qué: el linker dinámico usa open/stat internos sin pasar por nuestro openat().
void* dlopen(const char* filename, int flags) {
    LOAD_SYM(dlopen);
    if (filename && filename[0] == '/') {
        char new_path[PATH_MAX];
        if (nanoroot_redirect_path(filename, new_path, sizeof(new_path)) == 1) {
            return real_dlopen(new_path, flags);
        }
    }
    return real_dlopen(filename, flags);
}
