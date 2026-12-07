/*
 * pty_exec.c — Ejecución del proceso hijo PTY en Android (SELinux-safe).
 *
 * Resuelve el nativeLibraryDir desde /proc/self/maps, absolutiza LD_PRELOAD
 * y LD_LIBRARY_PATH, cambia cwd a HOME y ejecuta el binario usando la cadena:
 *   1) Con ld_preload: execve(linker64) con preload absoluto -> fallback dlopen
 *   2) Sin ld_preload: execve(bin) -> execve(linker64) -> fallback dlopen+main
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "pty_exec.h"
#include "util.h"

extern char** environ;

// Qué hace: obtiene el directorio de librerías nativas donde vive libnanoshell.so.
// Cómo: lee /proc/self/maps buscando "/libnanoshell.so" e incluye '/' final.
// Por qué: en el hijo, dlopen("libnanoroot.so") relativo falla por namespace; se expone
// para llamarla antes de fork() y evitar fopen/malloc no async-signal-safe tras fork().
void pty_find_own_libdir(char* out, size_t out_sz) {
    out[0] = '\0';
    FILE* f = fopen("/proc/self/maps", "re");
    if (!f) return;

    char line[1024];
    while (fgets(line, sizeof(line), f)) {
        const char* hit = strstr(line, "/libnanoshell.so");
        if (!hit) continue;
        const char* start = hit;
        while (start > line && start[-1] != ' ') start--;
        size_t len = (size_t)(hit - start) + 1; // incluye '/' final
        if (len > 0 && len < out_sz) {
            memcpy(out, start, len);
            out[len] = '\0';
            break;
        }
    }
    fclose(f);
}

// Qué hace: absolutiza LD_PRELOAD heredado y añade libdir a LD_LIBRARY_PATH.
// Por qué: evita "library libnanoroot.so not found" en binarios app_data y
// permite resolver librerías compartidas empacadas en jniLibs.
static void _normalize_dynamic_loader_env(const char* libdir) {
    if (!libdir || !libdir[0]) return;

    const char* cur_pl = getenv("LD_PRELOAD");
    if (cur_pl && cur_pl[0] && cur_pl[0] != '/') {
        char abs_pl[512] = {0};
        snprintf(abs_pl, sizeof(abs_pl), "%s%s", libdir, cur_pl);
        if (access(abs_pl, R_OK) == 0) {
            setenv("LD_PRELOAD", abs_pl, 1);
        } else {
            unsetenv("LD_PRELOAD");
        }
    }

    const char* cur_lp = getenv("LD_LIBRARY_PATH");
    if (!cur_lp || !cur_lp[0]) {
        setenv("LD_LIBRARY_PATH", libdir, 1);
    } else {
        char combined[1024] = {0};
        snprintf(combined, sizeof(combined), "%s:%s", libdir, cur_lp);
        setenv("LD_LIBRARY_PATH", combined, 1);
    }
}

// Qué hace: intenta lanzar bin mediante /system/bin/linker64 (trusted path SELinux).
// Cómo: construye argv = ["/system/bin/linker64", bin, argv[1..], NULL].
// Por qué helper único: elimina la duplicación previa entre ramas con/sin preload.
static void _exec_via_linker64(const char* bin, const char* const argv[]) {
    int argc = count_argv(argv);
    char** linker_argv = malloc(sizeof(char*) * (size_t)(argc + 2));
    if (!linker_argv) return;

    linker_argv[0] = "/system/bin/linker64";
    linker_argv[1] = (char*)bin;
    for (int i = 1; i < argc; i++) {
        linker_argv[i + 1] = (char*)argv[i];
    }
    linker_argv[argc + 1] = NULL;

    execve("/system/bin/linker64", linker_argv, environ);
    fprintf(stderr, "pty: execve(linker64,%s) falló: %s — usando dlopen\n",
            bin, strerror(errno));
    free(linker_argv);
}

// Qué hace: último recurso cuando execve es bloqueado: carga bin vía dlopen
// y llama a su símbolo main(argc, argv). Aplica RLIMIT_AS después de dlopen
// para no romper el allocator CFI shadow del linker de Android.
__attribute__((noreturn))
static void _run_via_dlopen(const char* bin, const char* const argv[]) {
    void* handle = dlopen(bin, RTLD_NOW | RTLD_GLOBAL);
    if (!handle) {
        fprintf(stderr, "pty: dlopen(%s) failed: %s\n", bin, dlerror());
        _exit(127);
    }

    typedef int (*main_fn)(int, char**);
    main_fn entry = (main_fn)dlsym(handle, "main");
    if (!entry) entry = (main_fn)dlsym(handle, "_main");
    if (!entry) {
        fprintf(stderr, "pty: dlsym(main) in %s failed: %s\n", bin, dlerror());
        dlclose(handle);
        _exit(127);
    }

    int argc = count_argv(argv);
    char** mutable_argv = malloc(sizeof(char*) * (size_t)(argc + 1));
    if (!mutable_argv) _exit(126);
    for (int i = 0; i < argc; i++) mutable_argv[i] = strdup(argv[i]);
    mutable_argv[argc] = NULL;

    apply_rlimit_as();
    int rc = entry(argc, mutable_argv);

    for (int i = 0; i < argc; i++) free(mutable_argv[i]);
    free(mutable_argv);
    dlclose(handle);
    _exit(rc);
}

// Qué hace: resuelve preload absoluto y ejecuta el binario con fakechroot activo.
__attribute__((noreturn))
static void _exec_with_preload(const char* bin, const char* const argv[],
                               const char* libdir, const char* ld_preload) {
    char abs_preload[512] = {0};
    if (ld_preload[0] == '/') {
        snprintf(abs_preload, sizeof(abs_preload), "%s", ld_preload);
    } else if (libdir && libdir[0]) {
        snprintf(abs_preload, sizeof(abs_preload), "%s%s", libdir, ld_preload);
    }

    if (abs_preload[0]) {
        if (access(abs_preload, R_OK) == 0) {
            setenv("LD_PRELOAD", abs_preload, 1);
        } else {
            fprintf(stderr, "pty: preload %s no existe\n", abs_preload);
        }
    }

    _exec_via_linker64(bin, argv);

    const char* preload_path = abs_preload[0] ? abs_preload : ld_preload;
    void* ph = dlopen(preload_path, RTLD_NOW | RTLD_GLOBAL);
    if (!ph) {
        fprintf(stderr, "pty: dlopen(%s) warning: %s\n", preload_path, dlerror());
    } else {
        setenv("LD_PRELOAD", preload_path, 1);
    }
    _run_via_dlopen(bin, argv);
}

// Qué hace: punto de entrada único del hijo PTY tras fork() + login_tty().
// Cómo: reutiliza precomputed_libdir (calculado antes de fork) y solo consulta
// /proc/self/maps si el llamador pasó NULL.
void pty_exec_child(const char* const argv[],
                    const char* ld_preload,
                    const char* precomputed_libdir) {
    const char* bin = (argv && argv[0]) ? argv[0] : NULL;
    if (!bin) _exit(127);

    char libdir_buf[512] = {0};
    const char* libdir = precomputed_libdir;
    if (!libdir || !libdir[0]) {
        pty_find_own_libdir(libdir_buf, sizeof(libdir_buf));
        libdir = libdir_buf;
    }
    _normalize_dynamic_loader_env(libdir);

    // TER-09: el cwd heredado "/" es denegado por SELinux al listar; mover a HOME.
    const char* home = getenv("HOME");
    if (home && home[0]) {
        if (chdir(home) != 0) { /* best-effort */ }
    }

    if (ld_preload && ld_preload[0]) {
        _exec_with_preload(bin, argv, libdir, ld_preload);
    }

    execve(bin, (char* const*)argv, environ);
    fprintf(stderr, "pty: execve(%s) falló: %s — usando linker64\n",
            bin, strerror(errno));

    _exec_via_linker64(bin, argv);
    _run_via_dlopen(bin, argv);
}
