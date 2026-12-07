/*
 * nanoroot_fs.c — Intercepts de sistema de archivos y cwd virtual.
 *
 * Redirige llamadas POSIX (open, openat, stat, lstat, fstatat, access,
 * faccessat, mkdir, mkdirat, opendir, readlink, realpath, unlink, rename,
 * chdir, getcwd) hacia el sandbox $NANO_ROOTFS.
 */

#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "nanoroot_path.h"
#include "nanoroot_state.h"

static int (*real_open)(const char*, int, ...) = NULL;
static int (*real_openat)(int, const char*, int, ...) = NULL;
static int (*real_stat)(const char*, struct stat*) = NULL;
static int (*real_lstat)(const char*, struct stat*) = NULL;
static int (*real_fstatat)(int, const char*, struct stat*, int) = NULL;
static int (*real_access)(const char*, int) = NULL;
static int (*real_faccessat)(int, const char*, int, int) = NULL;
static int (*real_mkdir)(const char*, mode_t) = NULL;
static int (*real_mkdirat)(int, const char*, mode_t) = NULL;
static DIR* (*real_opendir)(const char*) = NULL;
static ssize_t (*real_readlink)(const char*, char*, size_t) = NULL;
static char* (*real_realpath)(const char*, char*) = NULL;
static int (*real_unlink)(const char*) = NULL;
static int (*real_rename)(const char*, const char*) = NULL;
static int (*real_chdir)(const char*) = NULL;
static char* (*real_getcwd)(char*, size_t) = NULL;

// Qué hace: devuelve new_path si pathname es redirigido; si no, pathname original.
static const char* _map_or_orig(const char* path, char* buf, size_t sz) {
    return (nanoroot_redirect_path(path, buf, sz) == 1) ? buf : path;
}

int open(const char* pathname, int flags, ...) {
    LOAD_SYM(open);
    mode_t mode = 0;
    if (flags & O_CREAT) {
        va_list ap;
        va_start(ap, flags);
        mode = va_arg(ap, mode_t);
        va_end(ap);
    }
    char new_path[PATH_MAX];
    return real_open(_map_or_orig(pathname, new_path, sizeof(new_path)), flags, mode);
}

int openat(int dirfd, const char* pathname, int flags, ...) {
    LOAD_SYM(openat);
    mode_t mode = 0;
    if (flags & O_CREAT) {
        va_list ap;
        va_start(ap, flags);
        mode = va_arg(ap, mode_t);
        va_end(ap);
    }
    char new_path[PATH_MAX];
    const char* target = (pathname && pathname[0] == '/')
        ? _map_or_orig(pathname, new_path, sizeof(new_path))
        : pathname;
    return real_openat(dirfd, target, flags, mode);
}

int stat(const char* pathname, struct stat* statbuf) {
    LOAD_SYM(stat);
    char new_path[PATH_MAX];
    return real_stat(_map_or_orig(pathname, new_path, sizeof(new_path)), statbuf);
}

int lstat(const char* pathname, struct stat* statbuf) {
    LOAD_SYM(lstat);
    char new_path[PATH_MAX];
    return real_lstat(_map_or_orig(pathname, new_path, sizeof(new_path)), statbuf);
}

int fstatat(int dirfd, const char* pathname, struct stat* statbuf, int flags) {
    LOAD_SYM(fstatat);
    char new_path[PATH_MAX];
    const char* target = (pathname && pathname[0] == '/')
        ? _map_or_orig(pathname, new_path, sizeof(new_path))
        : pathname;
    return real_fstatat(dirfd, target, statbuf, flags);
}

int access(const char* pathname, int mode) {
    LOAD_SYM(access);
    char new_path[PATH_MAX];
    return real_access(_map_or_orig(pathname, new_path, sizeof(new_path)), mode);
}

int faccessat(int dirfd, const char* pathname, int mode, int flags) {
    LOAD_SYM(faccessat);
    char new_path[PATH_MAX];
    const char* target = (pathname && pathname[0] == '/')
        ? _map_or_orig(pathname, new_path, sizeof(new_path))
        : pathname;
    return real_faccessat(dirfd, target, mode, flags);
}

int mkdir(const char* pathname, mode_t mode) {
    LOAD_SYM(mkdir);
    char new_path[PATH_MAX];
    return real_mkdir(_map_or_orig(pathname, new_path, sizeof(new_path)), mode);
}

int mkdirat(int dirfd, const char* pathname, mode_t mode) {
    LOAD_SYM(mkdirat);
    char new_path[PATH_MAX];
    const char* target = (pathname && pathname[0] == '/')
        ? _map_or_orig(pathname, new_path, sizeof(new_path))
        : pathname;
    return real_mkdirat(dirfd, target, mode);
}

DIR* opendir(const char* name) {
    LOAD_SYM(opendir);
    char new_path[PATH_MAX];
    return real_opendir(_map_or_orig(name, new_path, sizeof(new_path)));
}

ssize_t readlink(const char* pathname, char* buf, size_t bufsiz) {
    LOAD_SYM(readlink);
    char new_path[PATH_MAX];
    return real_readlink(_map_or_orig(pathname, new_path, sizeof(new_path)), buf, bufsiz);
}

char* realpath(const char* path, char* resolved_path) {
    LOAD_SYM(realpath);
    char new_path[PATH_MAX];
    return real_realpath(_map_or_orig(path, new_path, sizeof(new_path)), resolved_path);
}

int unlink(const char* pathname) {
    LOAD_SYM(unlink);
    char new_path[PATH_MAX];
    return real_unlink(_map_or_orig(pathname, new_path, sizeof(new_path)));
}

int rename(const char* oldpath, const char* newpath) {
    LOAD_SYM(rename);
    char new_old[PATH_MAX], new_new[PATH_MAX];
    return real_rename(
        _map_or_orig(oldpath, new_old, sizeof(new_old)),
        _map_or_orig(newpath, new_new, sizeof(new_new))
    );
}

// Qué hace: actualiza el cwd real (redirigido) y mantiene sincronizado g_nanoroot_vcwd.
int chdir(const char* path) {
    LOAD_SYM(chdir);
    if (!path || !path[0]) { errno = ENOENT; return -1; }
    if (!g_nanoroot_prefix_len || !g_nanoroot_vcwd[0]) return real_chdir(path);

    char vpath[PATH_MAX];
    if (path[0] == '/') snprintf(vpath, sizeof(vpath), "%s", path);
    else snprintf(vpath, sizeof(vpath), "%s/%s", g_nanoroot_vcwd, path);

    char vnorm[PATH_MAX];
    nanoroot_normalize_vpath(vpath, vnorm, sizeof(vnorm));

    char mapped[PATH_MAX];
    const char* target = _map_or_orig(vnorm, mapped, sizeof(mapped));
    int rc = real_chdir(target);
    if (rc == 0) {
        const char* v = nanoroot_real_to_virtual(target);
        strncpy(g_nanoroot_vcwd, v, sizeof(g_nanoroot_vcwd) - 1);
        g_nanoroot_vcwd[sizeof(g_nanoroot_vcwd) - 1] = '\0';
    }
    return rc;
}

// Qué hace: devuelve el cwd virtual (/home en vez de /data/user/0/.../files/nano/home).
char* getcwd(char* buf, size_t size) {
    LOAD_SYM(getcwd);
    if (!g_nanoroot_vcwd[0]) return real_getcwd(buf, size);
    size_t need = strlen(g_nanoroot_vcwd) + 1;
    if (!buf) {
        if (size && size < need) { errno = ERANGE; return NULL; }
        char* out = malloc(need);
        if (!out) { errno = ENOMEM; return NULL; }
        memcpy(out, g_nanoroot_vcwd, need);
        return out;
    }
    if (size < need) { errno = ERANGE; return NULL; }
    memcpy(buf, g_nanoroot_vcwd, need);
    return buf;
}
