/*
 * nanoroot_path.c — Implementación de redirección y normalización de rutas.
 *
 * Mapea rutas Linux estándar (/usr, /etc, /tmp, /var, /home, /bin, /sbin, /lib)
 * y rutas Termux hardcodeadas hacia $NANO_ROOTFS, manteniendo intactas las
 * rutas del sistema Android (/proc, /dev, /sys, /system, /data, /sdcard, etc.).
 */

#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "nanoroot_path.h"
#include "nanoroot_state.h"

// Qué hace: verifica si path coincide exactamente con prefix o empieza por prefix/.
static int _has_dir_prefix(const char* path, const char* prefix, size_t len) {
    return strncmp(path, prefix, len) == 0 &&
           (path[len] == '/' || path[len] == '\0');
}

// Qué hace: determina si una ruta pertenece al árbol Linux que debe redirigirse.
static int _is_redirectable_linux_dir(const char* path) {
    static const char* const kDirs[] = {
        "/usr", "/etc", "/tmp", "/var", "/home", "/bin", "/sbin", "/lib", "/root"
    };
    for (size_t i = 0; i < sizeof(kDirs) / sizeof(kDirs[0]); i++) {
        if (_has_dir_prefix(path, kDirs[i], strlen(kDirs[i]))) return 1;
    }
    return 0;
}

// Qué hace: traduce path absoluto o prefijo Termux hacia g_nanoroot_prefix.
// Cómo: evalúa primero TERMUX_PREFIX (antes de /data) y luego passthroughs Android.
int nanoroot_redirect_path(const char* path, char* out, size_t out_size) {
    if (!path || !g_nanoroot_prefix_len || path[0] != '/') return 0;

    static const char* const kEarlyPass[] = {"/proc", "/dev", "/sys", "/system"};
    for (size_t i = 0; i < sizeof(kEarlyPass) / sizeof(kEarlyPass[0]); i++) {
        if (_has_dir_prefix(path, kEarlyPass[i], strlen(kEarlyPass[i]))) return 0;
    }

    if (_has_dir_prefix(path, TERMUX_PREFIX, TERMUX_PREFIX_LEN)) {
        int n = snprintf(out, out_size, "%s%s",
                         g_nanoroot_prefix, path + TERMUX_PREFIX_LEN);
        return (n < 0 || (size_t)n >= out_size) ? -1 : 1;
    }

    static const char* const kLatePass[] = {
        "/data", "/apex", "/storage", "/sdcard", "/vendor", "/odm", "/product"
    };
    for (size_t i = 0; i < sizeof(kLatePass) / sizeof(kLatePass[0]); i++) {
        if (_has_dir_prefix(path, kLatePass[i], strlen(kLatePass[i]))) return 0;
    }
    if (strcmp(path, "/etc/resolv.conf") == 0) return 0;
    if (!_is_redirectable_linux_dir(path)) return 0;

    const char* last_slash = strrchr(g_nanoroot_prefix, '/');
    if (!last_slash) return 0;
    size_t parent_len = (size_t)(last_slash - g_nanoroot_prefix);

    int n = -1;
    if (strncmp(path, "/usr", 4) == 0) {
        n = snprintf(out, out_size, "%s%s", g_nanoroot_prefix, path + 4);
    } else if (_has_dir_prefix(path, "/bin", 4) || _has_dir_prefix(path, "/lib", 4)) {
        n = snprintf(out, out_size, "%s%s", g_nanoroot_prefix, path);
    } else if (_has_dir_prefix(path, "/sbin", 5)) {
        n = snprintf(out, out_size, "%s/bin%s", g_nanoroot_prefix, path + 5);
    } else {
        if (parent_len + strlen(path) >= out_size) return -1;
        memcpy(out, g_nanoroot_prefix, parent_len);
        strcpy(out + parent_len, path);
        return 1;
    }
    return (n < 0 || (size_t)n >= out_size) ? -1 : 1;
}

// Qué hace: quita el prefijo ".../files/nano" para mostrar cwd virtual limpio.
const char* nanoroot_real_to_virtual(const char* real_path) {
    if (!real_path || !real_path[0]) return "/";
    if (!strstr(g_nanoroot_prefix, "/files/nano")) return real_path;
    const char* r = strstr(real_path, "/files/nano");
    if (!r) return real_path;
    r += strlen("/files/nano");
    return (*r == '\0') ? "/" : r;
}

// Qué hace: normaliza léxicamente componentes '.' y '..' de una ruta virtual.
void nanoroot_normalize_vpath(const char* in, char* out, size_t out_sz) {
    if (!in || !in[0]) {
        if (out_sz > 1) { out[0] = '/'; out[1] = '\0'; }
        else if (out_sz == 1) { out[0] = '\0'; }
        return;
    }
    char tmp[PATH_MAX];
    strncpy(tmp, in, sizeof(tmp) - 1);
    tmp[sizeof(tmp) - 1] = '\0';

    char* comps[128];
    int n = 0;
    char* save = NULL;
    for (char* tok = strtok_r(tmp, "/", &save); tok; tok = strtok_r(NULL, "/", &save)) {
        if (strcmp(tok, ".") == 0) continue;
        if (strcmp(tok, "..") == 0) { if (n > 0) n--; continue; }
        if (n < 128) comps[n++] = tok;
    }

    size_t pos = 1;
    out[0] = '/';
    for (int i = 0; i < n; i++) {
        size_t l = strlen(comps[i]);
        if (pos + l >= out_sz - 1) break;
        memcpy(out + pos, comps[i], l);
        pos += l;
        out[pos++] = '/';
    }
    if (pos > 1) pos--;
    out[pos] = '\0';
}

// Qué hace: sustituye todas las ocurrencias de TERMUX_PREFIX por g_nanoroot_prefix.
int nanoroot_rewrite_termux_refs(const char* in, char* out, size_t out_size) {
    if (!in || !g_nanoroot_prefix_len) return 0;
    size_t out_pos = 0;
    const char* p = in;
    int replaced = 0;
    while (*p) {
        const char* hit = strstr(p, TERMUX_PREFIX);
        size_t chunk = hit ? (size_t)(hit - p) : strlen(p);
        if (out_pos + chunk + 1 > out_size) { out[out_pos] = '\0'; return replaced; }
        memcpy(out + out_pos, p, chunk);
        out_pos += chunk;
        if (!hit) break;
        if (out_pos + g_nanoroot_prefix_len + 1 > out_size) {
            out[out_pos] = '\0';
            return replaced;
        }
        memcpy(out + out_pos, g_nanoroot_prefix, g_nanoroot_prefix_len);
        out_pos += g_nanoroot_prefix_len;
        p = hit + TERMUX_PREFIX_LEN;
        replaced = 1;
    }
    out[out_pos] = '\0';
    return replaced;
}

// Qué hace: reescribe entradas de argv que contengan TERMUX_PREFIX embebido.
char** nanoroot_rewrite_argv(char* const argv[]) {
    if (!argv || !g_nanoroot_prefix_len) return NULL;
    int argc = 0;
    while (argv[argc]) argc++;
    char** out = calloc((size_t)argc + 1, sizeof(char*));
    if (!out) return NULL;
    int any = 0;
    for (int i = 0; i < argc; i++) {
        char buf[4096];
        if (argv[i] && nanoroot_rewrite_termux_refs(argv[i], buf, sizeof(buf))) {
            out[i] = strdup(buf);
            any = 1;
        } else {
            out[i] = argv[i];
        }
    }
    if (!any) { free(out); return NULL; }
    return out;
}

void nanoroot_free_rewritten_argv(char** rewritten, char* const original[]) {
    if (!rewritten) return;
    for (int i = 0; original[i]; i++) {
        if (rewritten[i] != original[i]) free(rewritten[i]);
    }
    free(rewritten);
}

// Qué hace: aplica redirect_path y sustituye el script /bin/xkbcomp por su ELF real.
// Por qué: SELinux bloquea execve de scripts shell y linker64 solo carga ELFs.
const char* nanoroot_resolve_exec_target(const char* pathname,
                                         char* buf,
                                         size_t buf_sz) {
    const char* target = pathname;
    if (nanoroot_redirect_path(pathname, buf, buf_sz) == 1) {
        target = buf;
    }
    size_t tlen = strlen(target);
    if (tlen >= 12 && strcmp(target + tlen - 12, "/bin/xkbcomp") == 0) {
        int n = snprintf(buf, buf_sz, "%s/xkbcomp.real", g_nanoroot_prefix);
        if (n > 0 && (size_t)n < buf_sz) target = buf;
    }
    return target;
}
