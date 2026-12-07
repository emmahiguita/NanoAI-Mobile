/*
 * nanoroot.c — Inicialización de libnanoroot.so e intercepts de IPC/sockets.
 *
 * Define el estado global (nanoroot_state.h), inicializa g_nanoroot_prefix y
 * g_nanoroot_vcwd en el constructor (__attribute__((constructor))), y redirige
 * sockets AF_UNIX (bind/connect para X11) y shmget (ENOSYS seguro bajo seccomp).
 *
 * Los intercepts de sistema de archivos viven en nanoroot_fs.c, los de
 * ejecución en nanoroot_exec.c y la traducción de rutas en nanoroot_path.c.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/shm.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#include "nanoroot_path.h"
#include "nanoroot_state.h"

char g_nanoroot_prefix[PATH_MAX] = {0};
size_t g_nanoroot_prefix_len = 0;
char g_nanoroot_vcwd[PATH_MAX] = {0};
int g_nanoroot_debug = 0;

static int (*real_bind)(int, const struct sockaddr*, socklen_t) = NULL;
static int (*real_connect)(int, const struct sockaddr*, socklen_t) = NULL;

// Qué hace: evita SIGSYS por seccomp en Android (CONFIG_SYSVIPC=n).
// Por qué: GTK/cairo/Mesa hacen fallback limpio cuando shmget retorna ENOSYS.
int shmget(key_t key, size_t size, int shmflg) {
    (void)key; (void)size; (void)shmflg;
    errno = ENOSYS;
    return -1;
}

// Qué hace: redirige sun_path de sockets AF_UNIX (ej. /tmp/.X11-unix/X1) y
// recalcula addrlen para que el kernel no trunque la ruta más larga.
// Retorna 1 si copy/new_len quedaron listos, 0 si addr pasa sin cambios.
static int _prepare_unix_sockaddr(const struct sockaddr* addr,
                                  socklen_t addrlen,
                                  struct sockaddr_un* copy_out,
                                  socklen_t* new_len_out) {
    if (!addr || addr->sa_family != AF_UNIX ||
        addrlen <= (socklen_t)offsetof(struct sockaddr_un, sun_path)) {
        return 0;
    }
    const struct sockaddr_un* sun = (const struct sockaddr_un*)addr;
    if (sun->sun_path[0] != '/') return 0; // ignora sockets abstractos (\0...)

    char new_path[sizeof(sun->sun_path)];
    if (nanoroot_redirect_path(sun->sun_path, new_path, sizeof(new_path)) != 1) {
        return 0;
    }
    *copy_out = *sun;
    strncpy(copy_out->sun_path, new_path, sizeof(copy_out->sun_path) - 1);
    copy_out->sun_path[sizeof(copy_out->sun_path) - 1] = '\0';
    *new_len_out = (socklen_t)offsetof(struct sockaddr_un, sun_path) +
                   (socklen_t)strlen(new_path) + 1;
    return 1;
}

int bind(int sockfd, const struct sockaddr* addr, socklen_t addrlen) {
    LOAD_SYM(bind);
    struct sockaddr_un copy;
    socklen_t new_len = 0;
    if (_prepare_unix_sockaddr(addr, addrlen, &copy, &new_len)) {
        int r = real_bind(sockfd, (struct sockaddr*)&copy, new_len);
        DEBUGF("nanoroot: bind -> %s (rc=%d errno=%d)\n",
               copy.sun_path, r, r < 0 ? errno : 0);
        return r;
    }
    return real_bind(sockfd, addr, addrlen);
}

int connect(int sockfd, const struct sockaddr* addr, socklen_t addrlen) {
    LOAD_SYM(connect);
    struct sockaddr_un copy;
    socklen_t new_len = 0;
    if (_prepare_unix_sockaddr(addr, addrlen, &copy, &new_len)) {
        int r = real_connect(sockfd, (struct sockaddr*)&copy, new_len);
        DEBUGF("nanoroot: connect -> %s (rc=%d errno=%d)\n",
               copy.sun_path, r, r < 0 ? errno : 0);
        return r;
    }
    return real_connect(sockfd, addr, addrlen);
}

// Qué hace: inicializa prefijo, nivel de debug y cwd virtual al cargar la .so.
__attribute__((constructor)) static void nanoroot_init(void) {
    const char* env = getenv("NANO_ROOTFS");
    if (!env) return;

    const char* debug_env = getenv("NANO_ROOT_DEBUG");
    g_nanoroot_debug = debug_env && strcmp(debug_env, "1") == 0;

    strncpy(g_nanoroot_prefix, env, sizeof(g_nanoroot_prefix) - 1);
    g_nanoroot_prefix[sizeof(g_nanoroot_prefix) - 1] = '\0';
    g_nanoroot_prefix_len = strlen(g_nanoroot_prefix);
    while (g_nanoroot_prefix_len > 0 &&
           g_nanoroot_prefix[g_nanoroot_prefix_len - 1] == '/') {
        g_nanoroot_prefix[--g_nanoroot_prefix_len] = '\0';
    }

    DEBUGF("nanoroot: prefix=%s (len=%zu)\n",
           g_nanoroot_prefix, g_nanoroot_prefix_len);

    char cwd[PATH_MAX];
    if (getcwd(cwd, sizeof(cwd))) {
        const char* v = nanoroot_real_to_virtual(cwd);
        strncpy(g_nanoroot_vcwd, v, sizeof(g_nanoroot_vcwd) - 1);
        g_nanoroot_vcwd[sizeof(g_nanoroot_vcwd) - 1] = '\0';
        DEBUGF("nanoroot: vcwd=%s (real=%s)\n", g_nanoroot_vcwd, cwd);
    }
}
