/*
 * nanoshell_pipe.c — Lectura concurrente de pipes (poll) y linker64 helper.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <limits.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "nanoshell_pipe.h"

extern char** environ;

typedef struct {
    char* buf;
    size_t len;
    size_t cap;
    int eof;
} _PipeStream;

// Qué hace: lee un fragmento de pipe_fd y crece el buffer hasta kMaxOutputBytes.
// Retorna 1 para continuar, 0 si hubo error fatal de realloc.
static int _drain_stream_fd(struct pollfd* pfd, _PipeStream* s) {
    static const size_t kMaxOutputBytes = 50 * 1024 * 1024;
    static const char kTruncMsg[] = "\n[SALIDA TRUNCADA a 50MB]\n";

    if (!(pfd->revents & (POLLIN | POLLHUP))) return 1;

    if (s->len >= kMaxOutputBytes) {
        if (!s->eof) {
            size_t tlen = sizeof(kTruncMsg) - 1;
            if (s->len + tlen < s->cap) {
                memcpy(s->buf + s->len, kTruncMsg, tlen);
                s->len += tlen;
            }
        }
        s->eof = 1;
        pfd->fd = -1;
        return 1;
    }

    ssize_t n = read(pfd->fd, s->buf + s->len, s->cap - s->len - 1);
    if (n <= 0) {
        s->eof = 1;
        pfd->fd = -1;
        return 1;
    }

    s->len += (size_t)n;
    if (s->len >= s->cap - 1) {
        if (s->cap >= kMaxOutputBytes) {
            s->eof = 1;
            pfd->fd = -1;
            return 1;
        }
        size_t new_cap = s->cap * 2;
        if (new_cap > kMaxOutputBytes + 256) new_cap = kMaxOutputBytes + 256;
        char* nb = realloc(s->buf, new_cap);
        if (!nb) return 0;
        s->buf = nb;
        s->cap = new_cap;
    }
    return 1;
}

// Qué hace: drena stdout y stderr en paralelo usando poll(-1) hasta EOF.
int nanoshell_collect_pipes(
    int out_fd, int err_fd,
    char** out_stdout, char** out_stderr,
    size_t* out_stdout_len, size_t* out_stderr_len
) {
    _PipeStream out_s = { malloc(4096), 0, 4096, 0 };
    _PipeStream err_s = { malloc(4096), 0, 4096, 0 };
    if (!out_s.buf || !err_s.buf) {
        free(out_s.buf);
        free(err_s.buf);
        *out_stdout = strdup("");
        *out_stderr = strdup("");
        return -1;
    }

    struct pollfd fds[2];
    fds[0].fd = out_fd; fds[0].events = POLLIN;
    fds[1].fd = err_fd; fds[1].events = POLLIN;

    while (!out_s.eof || !err_s.eof) {
        int ret = poll(fds, 2, -1);
        if (ret < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (!_drain_stream_fd(&fds[0], &out_s)) break;
        if (!_drain_stream_fd(&fds[1], &err_s)) break;
    }

    out_s.buf[out_s.len] = '\0';
    err_s.buf[err_s.len] = '\0';
    *out_stdout = out_s.buf;
    *out_stderr = err_s.buf;
    if (out_stdout_len) *out_stdout_len = out_s.len;
    if (out_stderr_len) *out_stderr_len = err_s.len;
    return 0;
}

// Qué hace: ejecuta binary_path vía /system/bin/linker64 (trusted path SELinux).
void nanoshell_exec_via_linker64(const char* binary_path, const char* const argv[]) {
    int argc_n = 0;
    while (argv && argv[argc_n]) argc_n++;

    const char* slash = strrchr(binary_path, '/');
    const char* base_name = slash ? slash + 1 : binary_path;
    int args_start = 0;
    if (argc_n > 0 && argv[0] &&
        (strcmp(argv[0], binary_path) == 0 || strcmp(argv[0], base_name) == 0)) {
        args_start = 1;
    }

    int n_args = argc_n - args_start;
    char** linker_argv = calloc((size_t)n_args + 3, sizeof(char*));
    if (!linker_argv) return;

    linker_argv[0] = "/system/bin/linker64";
    linker_argv[1] = (char*)binary_path;
    for (int i = 0; i < n_args; i++) {
        linker_argv[i + 2] = (char*)argv[args_start + i];
    }
    linker_argv[n_args + 2] = NULL;

    execve("/system/bin/linker64", linker_argv, environ);
    free(linker_argv);
}

void nanoshell_close_inherited_fds(void) {
    long max_fd = sysconf(_SC_OPEN_MAX);
    if (max_fd < 256) max_fd = 256;
    if (max_fd > 1024) max_fd = 1024;
    for (int fd = 3; fd < (int)max_fd; fd++) {
        close(fd);
    }
}

void nanoshell_apply_child_cwd(void) {
    const char* cwd = getenv("NANO_CWD");
    if (cwd && cwd[0]) {
        const char* eff_cwd = cwd;
        char resolved[PATH_MAX];
        if (access(cwd, F_OK) != 0 && cwd[0] == '/') {
            const char* rootfs = getenv("NANO_ROOTFS");
            if (rootfs && rootfs[0]) {
                snprintf(resolved, sizeof(resolved), "%s%s", rootfs, cwd);
                if (access(resolved, F_OK) == 0) eff_cwd = resolved;
            }
        }
        if (chdir(eff_cwd) != 0) {
            fprintf(stderr, "nanoshell: chdir(%s) fallo: %s\n", eff_cwd, strerror(errno));
            _exit(127);
        }
        return;
    }
    const char* home = getenv("HOME");
    if (home && home[0]) {
        if (chdir(home) != 0) { /* best-effort */ }
    }
}
