/*
 * nanoshell_preload.c — Carga de librerías base Termux y namespaces Android.
 *
 * Evita precargar todas las ~117 libs del rootfs (que disparaba SIGSEGV en el
 * driver GPU heredado) cargando solo las dependencias base de Termux.
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "nanoshell_preload.h"

static const char* const kRootfsBaseLibs[] = {
    "libc++_shared.so", "libandroid-support.so", "libandroid-glob.so",
    "libandroid-posix-semaphore.so", "libandroid-selinux.so",
    "libcrypto.so.3", "libssl.so.3", "libz.so.1", "libzstd.so.1",
    "libbz2.so.1.0", "liblzma.so.5", "libiconv.so", "libcharset.so",
    "libpcre2-8.so", "libffi.so", "libpng16.so", "libbrotlicommon.so",
    "libbrotlidec.so", "libfreetype.so", "libXau.so", "libXau.so.6",
    "libXdmcp.so", "libXdmcp.so.6", "libxcb.so", "libxcb.so.1",
    "libX11.so", "libX11.so.6", "libXext.so", "libXext.so.6",
    "libpixman-1.so", "libpixman-1.so.0", "libxfont2.so", "libxfont2.so.2",
    "libxkbfile.so", "libxkbfile.so.1", "libunistring.so", "libunistring.so.5",
    "libidn2.so", "libidn2.so.0", "libexpat.so", "libexpat.so.1",
    "libfontconfig.so", "libfontconfig.so.1", NULL
};

#if defined(__ANDROID__)
typedef struct android_namespace_t android_namespace_t;
typedef android_namespace_t* (*android_create_ns_t)(
    const char*, const char*, const char*, uint64_t, const char*, android_namespace_t*);
typedef android_namespace_t* (*android_get_ns_t)(const char*);
typedef void* (*android_dlopen_ext_t)(const char*, int, const void*);

struct _android_dlextinfo_compat {
    uint64_t flags;
    const char* library_path;
    void* library_fd;
    long library_offset;
    const android_namespace_t* library_namespace;
    const char* library_soname;
    const char* target_sdk_version;
    const char* library_path_fd;
    void* library_path_offsets;
};
#endif

// Qué hace: precarga kRootfsBaseLibs dentro de classloader-namespace si existe.
void nanoshell_preload_rootfs_libs(const char* dir) {
    char path[600];
#if defined(__ANDROID__)
    android_get_ns_t get_ns = (android_get_ns_t)dlsym(RTLD_DEFAULT, "android_get_exported_namespace");
    android_dlopen_ext_t dlopen_ext = (android_dlopen_ext_t)dlsym(RTLD_DEFAULT, "android_dlopen_ext");
    android_namespace_t* ns = get_ns ? get_ns("classloader-namespace") : NULL;
#endif

    for (int i = 0; kRootfsBaseLibs[i] != NULL; i++) {
        snprintf(path, sizeof(path), "%s/%s", dir, kRootfsBaseLibs[i]);
        void* h = NULL;
#if defined(__ANDROID__)
        if (dlopen_ext && ns) {
            struct _android_dlextinfo_compat ext;
            memset(&ext, 0, sizeof(ext));
            ext.flags = 0x200; // ANDROID_DLEXT_USE_NAMESPACE
            ext.library_namespace = ns;
            h = dlopen_ext(path, RTLD_NOW | RTLD_GLOBAL, &ext);
        }
#endif
        if (!h) h = dlopen(path, RTLD_NOW | RTLD_GLOBAL);
        if (!h) {
            fprintf(stderr, "nanoshell: preload %s warning: %s\n", path, dlerror());
        }
    }
    fprintf(stderr, "nanoshell: preload done for %s\n", dir);
}

// Qué hace: abre dl_path en un namespace aislado con permitted_paths=usr/lib.
// Por qué no usa ANDROID_DLEXT_EXTEND_RELAXED: en Android 14+ provoca SIGABRT.
void* nanoshell_dlopen_rootfs(const char* dl_path) {
    void* handle = NULL;
#if defined(__ANDROID__)
    android_create_ns_t create_ns = (android_create_ns_t)dlsym(RTLD_DEFAULT, "android_create_namespace");
    android_dlopen_ext_t dlopen_ext = (android_dlopen_ext_t)dlsym(RTLD_DEFAULT, "android_dlopen_ext");
    android_get_ns_t get_ns = (android_get_ns_t)dlsym(RTLD_DEFAULT, "android_get_exported_namespace");

    const char* nano_rootfs = getenv("NANO_ROOTFS");
    char libdir[512];
    if (nano_rootfs && nano_rootfs[0]) {
        snprintf(libdir, sizeof(libdir), "%s/lib", nano_rootfs);
    } else {
        snprintf(libdir, sizeof(libdir), "%s", "/data/data/com.termux/files/usr/lib");
    }

    struct _android_dlextinfo_compat ext;
    if (create_ns && dlopen_ext) {
        android_namespace_t* app_ns = get_ns ? get_ns("classloader-namespace") : NULL;
        android_namespace_t* ns = create_ns("nanoai_rootfs", libdir, libdir, 0x1, libdir, app_ns);
        if (ns) {
            memset(&ext, 0, sizeof(ext));
            ext.flags = 0x200;
            ext.library_namespace = ns;
            handle = dlopen_ext(dl_path, RTLD_NOW | RTLD_GLOBAL, &ext);
            if (!handle) fprintf(stderr, "nanoshell: ns1+parent: %s\n", dlerror());
        }
    }
    if (!handle && create_ns && dlopen_ext) {
        android_namespace_t* ns = create_ns("nanoai_rootfs2", libdir, libdir, 0x1, libdir, NULL);
        if (ns) {
            memset(&ext, 0, sizeof(ext));
            ext.flags = 0x200;
            ext.library_namespace = ns;
            handle = dlopen_ext(dl_path, RTLD_NOW | RTLD_GLOBAL, &ext);
            if (!handle) fprintf(stderr, "nanoshell: ns3 raiz: %s\n", dlerror());
        }
    }
#endif
    if (!handle) handle = dlopen(dl_path, RTLD_NOW | RTLD_GLOBAL);
    return handle;
}
