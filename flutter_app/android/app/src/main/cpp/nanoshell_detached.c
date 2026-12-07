/*
 * nanoshell_detached.c — Lanzamiento desacoplado de daemons gráficos (Xvnc/openbox/tint2).
 *
 * Usa setsid() para que los daemons sobrevivan a kill(-getpgrp()) del worker,
 * aplica apply_env() + libnanoroot.so, redirige logs por proceso y ejecuta con
 * cascada: execve directo -> /system/bin/linker64 -> android_dlopen_ext + entry.
 */

#define _GNU_SOURCE
#include <android/log.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "nanoshell_elf.h"
#include "nanoshell_pipe.h"
#include "util.h"

extern char** environ;

// Qué hace: exporta LD_PRELOAD=libnanoroot.so y la precarga en el hijo detached.
static void _load_nanoroot_for_detached(void) {
    const char* native_dir = getenv("NANO_NATIVE_LIB_DIR");
    static char preload_path[PATH_MAX];
    const char* target = "libnanoroot.so";

    if (native_dir && native_dir[0]) {
        snprintf(preload_path, sizeof(preload_path), "%s/libnanoroot.so", native_dir);
        target = preload_path;
    }
    setenv("LD_PRELOAD", target, 1);

    void* h = dlopen(target, RTLD_NOW | RTLD_GLOBAL);
    if (!h) {
        __android_log_print(ANDROID_LOG_WARN, "nanoshell-detached",
            "dlopen nanoroot failed (%s): %s", target, dlerror());
    }
}

// Qué hace: aplica defaults de entorno solo si Kotlin no los proveyó.
static void _apply_detached_env_defaults(const char* const envp[]) {
    apply_env(envp);
    if (!getenv("LD_LIBRARY_PATH")) {
        setenv("LD_LIBRARY_PATH",
               "/data/user/0/dev.nanoai.mobile/files/nano/usr/lib:"
               "/data/data/dev.nanoai.mobile/files/nano/usr/lib:"
               "/system/lib64", 1);
    }
    if (!getenv("HOME")) {
        setenv("HOME", "/data/user/0/dev.nanoai.mobile/files/nano/home", 1);
    }
    if (!getenv("TMPDIR")) {
        setenv("TMPDIR", "/data/user/0/dev.nanoai.mobile/files/nano/usr/tmp", 1);
    }
    if (!getenv("NANO_ROOTFS")) {
        setenv("NANO_ROOTFS", "/data/user/0/dev.nanoai.mobile/files/nano/usr", 1);
    }
}

// Qué hace: redirige stdout/stderr a .../usr/tmp/<daemon>_err.txt por proceso.
static void _redirect_daemon_log(const char* binary_path) {
    mkdir("/data/user/0/dev.nanoai.mobile/files/nano/usr/tmp", 0700);
    const char* lbase = strrchr(binary_path, '/');
    lbase = lbase ? lbase + 1 : binary_path;

    char logname[64];
    int li = 0;
    for (; lbase[li] && li < 47; li++) {
        logname[li] = (lbase[li] >= 'A' && lbase[li] <= 'Z')
            ? (char)(lbase[li] + 32) : lbase[li];
    }
    memcpy(logname + li, "_err.txt", 9);

    char logpath[576];
    snprintf(logpath, sizeof(logpath),
             "/data/user/0/dev.nanoai.mobile/files/nano/usr/tmp/%s", logname);
    int logfd = open(logpath, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (logfd >= 0) {
        dup2(logfd, STDOUT_FILENO);
        dup2(logfd, STDERR_FILENO);
        if (logfd > 2) close(logfd);
    }
}

// Qué hace: fallback dlopen + main/e_entry para daemons si execve y linker64 fallan.
__attribute__((noreturn))
static void _detached_dlopen_fallback(const char* binary_path,
                                      const char* const safe_argv[],
                                      int argc) {
    typedef void* (*android_dlopen_ext_t)(const char*, int, const void*);
    android_dlopen_ext_t dlopen_ext_fn =
        (android_dlopen_ext_t)dlsym(RTLD_DEFAULT, "android_dlopen_ext");

    char libdir[512];
    const char* bin_sep = strstr(binary_path, "/bin/");
    if (bin_sep) {
        snprintf(libdir, sizeof(libdir), "%.*s/lib",
                 (int)(bin_sep - binary_path), binary_path);
    } else {
        snprintf(libdir, sizeof(libdir),
                 "/data/user/0/dev.nanoai.mobile/files/nano/usr/lib");
    }

    struct {
        uint64_t flags; const char* library_path; void* library_fd;
        long library_offset; void* library_namespace; const char* library_soname;
        const char* target_sdk_version; const char* library_path_fd; void* library_path_offsets;
    } ext_info;
    memset(&ext_info, 0, sizeof(ext_info));
    ext_info.flags = 0x1; // ANDROID_DLEXT_USE_LIBRARY_PATH
    ext_info.library_path = libdir;

    void* handle = dlopen_ext_fn
        ? dlopen_ext_fn(binary_path, RTLD_NOW | RTLD_GLOBAL, &ext_info)
        : NULL;
    if (!handle) handle = dlopen(binary_path, RTLD_NOW | RTLD_GLOBAL);

    if (handle) {
        typedef int (*main_fn)(int, char**, char**);
        main_fn entry = (main_fn)dlsym(handle, "main");
        if (!entry) entry = (main_fn)dlsym(handle, "_main");
        if (entry) {
            int rc = entry(argc, (char**)safe_argv, environ);
            dlclose(handle);
            _exit(rc);
        }
#if defined(__aarch64__)
        void* elf_entry = nanoshell_resolve_elf_entry(handle, binary_path);
        if (elf_entry) {
            int rc = nanoshell_call_stack_entry(elf_entry, argc, (char**)safe_argv);
            _exit(rc);
        }
#endif
        dlclose(handle);
    }
    _exit(127);
}

// Qué hace: lanza un daemon gráfico en nueva sesión (setsid) sin waitpid.
int nanoshell_worker_spawn_detached(const char* binary_path,
                                    const char* const argv[],
                                    const char* const envp[]) {
    if (!binary_path || !binary_path[0]) return -1;

    const char* base_name = strrchr(binary_path, '/');
    base_name = base_name ? base_name + 1 : binary_path;
    const char* fallback_argv[] = { base_name, NULL };
    const char* const* safe_argv = (argv && argv[0]) ? argv : fallback_argv;

    pid_t pid = fork();
    if (pid < 0) return -1;

    if (pid == 0) {
        if (setsid() < 0) {
            __android_log_print(ANDROID_LOG_WARN, "nanoshell-detached",
                "setsid() failed: %s", strerror(errno));
        }
        _apply_detached_env_defaults(envp);
        _load_nanoroot_for_detached();
        _redirect_daemon_log(binary_path);

        execve(binary_path, (char* const*)safe_argv, environ);
        nanoshell_exec_via_linker64(binary_path, safe_argv);
        _detached_dlopen_fallback(binary_path, safe_argv, count_argv(safe_argv));
    }

    return (int)pid;
}
