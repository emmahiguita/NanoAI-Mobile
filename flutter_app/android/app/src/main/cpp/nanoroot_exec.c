/*
 * nanoroot_exec.c — Intercepts de ejecución (execve, execl, execvp, execvpe, popen, dlopen).
 *
 * Unifica la cascada SELinux (execve real -> /system/bin/linker64 -> dlopen+main)
 * para eliminar la duplicación previa entre execve, execvp y execvpe.
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "nanoroot_path.h"
#include "nanoroot_state.h"

extern char** environ;
typedef int (*main_t)(int, char**, char**);

static int (*real_execve)(const char*, char* const*, char* const*) = NULL;
static int (*real_execvp)(const char*, char* const*) = NULL;
static int (*real_execvpe)(const char*, char* const*, char* const*) = NULL;

static int g_dbg_exec_enabled = -1;

// Qué hace: escribe trazas de exec a $NANO_ROOTFS/tmp/nanoroot_exec.log si NANOROOT_DEBUG_EXEC=1.
static void _dbg_exec(const char* msg) {
    if (g_dbg_exec_enabled == -1) {
        const char* e = getenv("NANOROOT_DEBUG_EXEC");
        g_dbg_exec_enabled = (e && e[0] && e[0] != '0') ? 1 : 0;
    }
    if (g_dbg_exec_enabled != 1 || !g_nanoroot_prefix_len) return;
    char lp[PATH_MAX];
    snprintf(lp, sizeof(lp), "%s/tmp/nanoroot_exec.log", g_nanoroot_prefix);
    FILE* f = fopen(lp, "a");
    if (!f) return;
    fprintf(f, "%s\n", msg);
    fclose(f);
}

// Qué hace: intenta lanzar target mediante /system/bin/linker64 (trusted path SELinux).
// Por qué: linker64 construye auxv/TLS/namespaces limpios antes de cargar el binario.
static int _try_linker64(const char* target, char* const argv[], char* const envp[]) {
    if (!real_execve) {
        real_execve = dlsym(RTLD_NEXT, "execve");
        if (!real_execve) return -1;
    }
    int argc = 0;
    while (argv && argv[argc]) argc++;

    char** linker_argv = malloc(sizeof(char*) * (size_t)(argc + 2));
    if (!linker_argv) return -1;
    linker_argv[0] = "/system/bin/linker64";
    linker_argv[1] = (char*)target;
    for (int i = 1; i < argc; i++) linker_argv[i + 1] = argv[i];
    linker_argv[argc + 1] = NULL;

    int ret = real_execve("/system/bin/linker64", linker_argv, envp ? envp : environ);
    free(linker_argv);
    return ret;
}

// Qué hace: fallback común cuando execve falla con EACCES (SELinux).
// Cómo: intenta linker64 y, si falla, dlopen + dlsym("main"). No retorna si tiene éxito.
static void _exec_eacces_fallback(const char* target,
                                  char* const use_argv[],
                                  char* const envp[]) {
    if (_try_linker64(target, use_argv, envp) == 0) _exit(0);
    _dbg_exec("exec EACCES: linker64 falló");

    void* handle = dlopen(target, RTLD_NOW | RTLD_GLOBAL);
    _dbg_exec(handle ? "exec EACCES: dlopen OK" : "exec EACCES: dlopen falló");
    if (handle) {
        main_t binary_main = (main_t)dlsym(handle, "main");
        if (binary_main) {
            int argc = 0;
            while (use_argv && use_argv[argc]) argc++;
            int rc = binary_main(argc, (char**)use_argv,
                                 envp ? (char**)envp : environ);
            dlclose(handle);
            _exit(rc);
        }
        dlclose(handle);
    }
}

// Qué hace: núcleo compartido para execve() y execl().
static int _nano_execve_core(const char* pathname,
                             char* const argv[],
                             char* const envp[]) {
    LOAD_SYM(execve);
    char new_path[PATH_MAX];
    const char* target = nanoroot_resolve_exec_target(pathname, new_path, sizeof(new_path));

    char** eff_argv = nanoroot_rewrite_argv(argv);
    char* const* use_argv = eff_argv ? (char* const*)eff_argv : argv;

    int ret = real_execve(target, use_argv, envp);
    if (ret == -1 && errno == EACCES) {
        _exec_eacces_fallback(target, use_argv, envp);
        fprintf(stderr, "nanoroot: todos los intentos fallaron para %s\r\n", target);
        nanoroot_free_rewritten_argv(eff_argv, argv);
        errno = ENOEXEC;
        return -1;
    }

    nanoroot_free_rewritten_argv(eff_argv, argv);
    return ret;
}

int execve(const char* pathname, char* const argv[], char* const envp[]) {
    return _nano_execve_core(pathname, argv, envp);
}

// Qué hace: intercepta execl (bionic enlaza execl->execve internamente sin PLT).
int execl(const char* path, const char* arg0, ...) {
    va_list ap;
    va_start(ap, arg0);
    int cap = 16, n = 0;
    char** argv = calloc((size_t)cap, sizeof(char*));
    if (!argv) { va_end(ap); errno = ENOMEM; return -1; }
    argv[n++] = (char*)arg0;

    const char* a;
    while ((a = va_arg(ap, const char*)) != NULL) {
        if (n + 1 >= cap) {
            cap *= 2;
            char** na = realloc(argv, (size_t)cap * sizeof(char*));
            if (!na) { free(argv); va_end(ap); errno = ENOMEM; return -1; }
            argv = na;
        }
        argv[n++] = (char*)a;
    }
    va_end(ap);
    argv[n] = NULL;

    int ret = _nano_execve_core(path, argv, environ);
    free(argv);
    return ret;
}

int execvp(const char* file, char* const argv[]) {
    LOAD_SYM(execvp);
    char new_path[PATH_MAX];
    const char* target = nanoroot_resolve_exec_target(file, new_path, sizeof(new_path));
    char** eff_argv = nanoroot_rewrite_argv(argv);
    char* const* use_argv = eff_argv ? (char* const*)eff_argv : argv;

    int ret = real_execvp(target, use_argv);
    if (ret == -1 && errno == EACCES) {
        _exec_eacces_fallback(target, use_argv, NULL);
        nanoroot_free_rewritten_argv(eff_argv, argv);
        errno = ENOENT;
        return -1;
    }
    nanoroot_free_rewritten_argv(eff_argv, argv);
    return ret;
}

int execvpe(const char* file, char* const argv[], char* const envp[]) {
    LOAD_SYM(execvpe);
    char new_path[PATH_MAX];
    const char* target = nanoroot_resolve_exec_target(file, new_path, sizeof(new_path));
    char** eff_argv = nanoroot_rewrite_argv(argv);
    char* const* use_argv = eff_argv ? (char* const*)eff_argv : argv;

    int ret = real_execvpe(target, use_argv, envp);
    if (ret == -1 && errno == EACCES) {
        _exec_eacces_fallback(target, use_argv, envp);
        nanoroot_free_rewritten_argv(eff_argv, argv);
        errno = ENOENT;
        return -1;
    }
    nanoroot_free_rewritten_argv(eff_argv, argv);
    return ret;
}
