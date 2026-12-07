/*
 * pty_posix.c — Primitivas POSIX de PTY, I/O no bloqueante y ciclo de vida.
 *
 * Implementa la apertura del par master/slave, login_tty en el hijo y las
 * funciones públicas de lectura, escritura, redimensionado, señalización y
 * recolección de zombies (waitpid WNOHANG) declaradas en pty.h / pty_posix.h.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>

#include "pty.h"
#include "pty_posix.h"

// Almacenamiento por hilo para evitar carreras de escritura en diagnósticos PTY.
static _Thread_local char g_pty_error[512] = {0};

// Qué hace: expone el último error de PTY para diagnóstico desde JNI/caller.
const char* pty_last_error(void) { return g_pty_error; }

// Qué hace: formatea un error en g_pty_error de forma segura.
void pty_set_error(const char* fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(g_pty_error, sizeof(g_pty_error), fmt, ap);
    va_end(ap);
}

// Qué hace: abre un par PTY master/slave en Android (donde falta openpty).
// Cómo: posix_openpt -> grantpt -> unlockpt -> ptsname -> open(slave) + TIOCSWINSZ.
// Por qué FD_CLOEXEC en master: evita filtrar el fd a otros subprocesos.
int pty_open_pair(int* master_out, int* slave_out,
                  char* slave_name_out, size_t name_sz,
                  struct winsize* ws) {
    int m = posix_openpt(O_RDWR | O_NOCTTY);
    if (m < 0) {
        pty_set_error("posix_openpt: %s", strerror(errno));
        return -1;
    }
    fcntl(m, F_SETFD, FD_CLOEXEC);

    if (grantpt(m) != 0) {
        pty_set_error("grantpt: %s", strerror(errno));
        close(m);
        return -1;
    }
    if (unlockpt(m) != 0) {
        pty_set_error("unlockpt: %s", strerror(errno));
        close(m);
        return -1;
    }

    char* sname = ptsname(m);
    if (!sname) {
        pty_set_error("ptsname: %s", strerror(errno));
        close(m);
        return -1;
    }

    int s = open(sname, O_RDWR | O_NOCTTY);
    if (s < 0) {
        pty_set_error("open(slave %s): %s", sname, strerror(errno));
        close(m);
        return -1;
    }

    if (ws) ioctl(s, TIOCSWINSZ, ws);
    if (slave_name_out && name_sz > 0) {
        strncpy(slave_name_out, sname, name_sz - 1);
        slave_name_out[name_sz - 1] = '\0';
    }

    *master_out = m;
    *slave_out = s;
    return 0;
}

// Qué hace: asigna el slave PTY como terminal controlador del proceso hijo.
// Cómo: setsid() crea sesión propia; TIOCSCTTY vincula el TTY; dup2 redirige
// stdin/stdout/stderr para que isatty() sea true en la shell y apps TUI.
void pty_login_tty(int slave_fd) {
    setsid();
    ioctl(slave_fd, TIOCSCTTY, 0);
    dup2(slave_fd, STDIN_FILENO);
    dup2(slave_fd, STDOUT_FILENO);
    dup2(slave_fd, STDERR_FILENO);
    if (slave_fd > STDERR_FILENO) close(slave_fd);
}

// Qué hace: lectura no bloqueante del master PTY hacia Flutter (pty_jni.c).
// Por qué: retorna 0 tanto en EAGAIN como en EOF para respetar el contrato JNI.
int pty_read(int master_fd, char* buf, size_t bufsize) {
    if (!buf || bufsize == 0) return 0;
    ssize_t n = read(master_fd, buf, bufsize);
    if (n < 0) {
        if (errno == EAGAIN || errno == EWOULDBLOCK) return 0;
        return -1;
    }
    return (int)n;
}

// Qué hace: envía bytes de entrada (teclado/secuencias ANSI) al master PTY.
int pty_write(int fd, const char* data, size_t len) {
    if (!data || len == 0) return 0;
    ssize_t n = write(fd, data, len);
    if (n < 0) return (errno == EAGAIN || errno == EWOULDBLOCK) ? 0 : -1;
    return (int)n;
}

// Qué hace: actualiza filas y columnas del PTY mediante ioctl(TIOCSWINSZ).
// Por qué: las apps TUI (vim, htop) reciben SIGWINCH y reajustan su layout.
int pty_resize(int fd, unsigned short rows, unsigned short cols) {
    struct winsize ws;
    if (ioctl(fd, TIOCGWINSZ, &ws) == 0) {
        ws.ws_row = rows > 0 ? rows : ws.ws_row;
        ws.ws_col = cols > 0 ? cols : ws.ws_col;
        return ioctl(fd, TIOCSWINSZ, &ws);
    }
    ws.ws_row = rows > 0 ? rows : 24;
    ws.ws_col = cols > 0 ? cols : 80;
    ws.ws_xpixel = 0;
    ws.ws_ypixel = 0;
    return ioctl(fd, TIOCSWINSZ, &ws);
}

// Qué hace: cierra el descriptor master PTY cuando termina la sesión.
void pty_close(int fd) {
    if (fd >= 0) close(fd);
}

// Qué hace: envía una señal a todo el grupo de procesos (-pid) del hijo PTY.
// Por qué: así ^C o SIGTERM alcanza también a subprocesos (vim, sleep, pipes).
int pty_kill(pid_t pid, int signal) {
    if (pid <= 0) {
        errno = ESRCH;
        return -1;
    }
    return kill(-pid, signal);
}

// Qué hace: verifica sin bloquear si el hijo sigue vivo y recolecta zombies.
// Retorna: 1 vivo, 0 terminado (con *out_rc asignado), -1 error real.
int pty_is_alive(pid_t pid, int* out_rc) {
    if (pid <= 0) {
        if (out_rc) *out_rc = -1;
        return 0;
    }
    int st = 0;
    pid_t r = waitpid(pid, &st, WNOHANG);
    if (r == 0) return 1;
    if (r == pid) {
        if (out_rc) {
            if (WIFEXITED(st)) *out_rc = WEXITSTATUS(st);
            else if (WIFSIGNALED(st)) *out_rc = 128 + WTERMSIG(st);
            else *out_rc = 1;
        }
        return 0;
    }
    if (errno == ECHILD) {
        if (out_rc) *out_rc = -1;
        return 0;
    }
    return -1;
}
