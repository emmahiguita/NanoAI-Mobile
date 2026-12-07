/*
 * nanoroot_state.h — Estado global y macros compartidas de libnanoroot.so.
 *
 * Centraliza el prefijo del sandbox (NANO_ROOTFS), el directorio de trabajo
 * virtual (g_vcwd), la macro de diagnóstico DEBUGF y LOAD_SYM para resolver
 * símbolos reales de libc vía dlsym(RTLD_NEXT, ...).
 */

#pragma once
#ifndef NANOROOT_STATE_H
#define NANOROOT_STATE_H

#include <dlfcn.h>
#include <limits.h>
#include <stddef.h>
#include <stdio.h>
#include <unistd.h>

#define TERMUX_PREFIX "/data/data/com.termux/files/usr"
#define TERMUX_PREFIX_LEN (sizeof(TERMUX_PREFIX) - 1)

extern char g_nanoroot_prefix[PATH_MAX];
extern size_t g_nanoroot_prefix_len;
extern char g_nanoroot_vcwd[PATH_MAX];
extern int g_nanoroot_debug;

#define DEBUGF(...) do { \
    if (g_nanoroot_debug) { \
        fprintf(stderr, __VA_ARGS__); \
        fflush(stderr); \
    } \
} while (0)

// Resuelve de forma perezosa el símbolo real de libc usando RTLD_NEXT.
// Si falla, aborta con _exit(1) para evitar llamadas a puntero nulo.
#define LOAD_SYM(name) do { \
    if (!real_##name) { \
        real_##name = dlsym(RTLD_NEXT, #name); \
        if (!real_##name) { \
            fprintf(stderr, "nanoroot: dlsym(%s) failed\n", #name); \
            _exit(1); \
        } \
    } \
} while (0)

#endif // NANOROOT_STATE_H
