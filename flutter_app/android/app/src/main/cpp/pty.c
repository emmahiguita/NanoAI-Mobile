/*
 * pty.c — Orquestador de sesiones PTY (terminal interactiva) para libnanoshell.so.
 *
 * Coordina la apertura del par PTY (pty_posix.c), fork() del proceso hijo,
 * limpieza de descriptores heredados y lanzamiento del binario (pty_exec.c).
 * La API pública se mantiene intacta en pty.h.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include "pty.h"
#include "pty_exec.h"
#include "pty_posix.h"
#include "util.h"

// Qué hace: cierra descriptores heredados del proceso Flutter/ART en el hijo.
// Cómo: consulta _SC_OPEN_MAX acotado a [256, 1024] para no heredar sockets/pipes
// por encima de 256 ni bloquear con límites enormes de RLIMIT_NOFILE.
static void _close_inherited_fds(void) {
    long max_fd = sysconf(_SC_OPEN_MAX);
    if (max_fd < 256) max_fd = 256;
    if (max_fd > 1024) max_fd = 1024;
    for (int fd = 3; fd < (int)max_fd; fd++) {
        close(fd);
    }
}

// Qué hace: crea una sesión PTY completa y lanza el binario hijo en background.
// Cómo: pty_open_pair -> fork() -> hijo (login_tty, close fds, apply_env,
// pty_exec_child) / padre (cierra slave, configura master O_NONBLOCK).
int pty_spawn(PtySession* session,
              const char* const argv[],
              const char* const envp[],
              const char* ld_preload,
              unsigned short width,
              unsigned short height) {
    if (!session) {
        pty_set_error("null session");
        return -1;
    }
    session->master_fd = -1;
    session->child_pid = -1;

    struct winsize ws;
    ws.ws_row = height > 0 ? height : 24;
    ws.ws_col = width > 0 ? width : 80;
    ws.ws_xpixel = 0;
    ws.ws_ypixel = 0;

    int master = -1;
    int slave = -1;
    if (pty_open_pair(&master, &slave, session->slave_name,
                      sizeof(session->slave_name), &ws) != 0) {
        return -1;
    }

    // Resuelve libdir ANTES de fork() para no llamar fopen/malloc en el hijo
    // dentro de un proceso multihilo (Flutter + ART).
    char libdir[512] = {0};
    pty_find_own_libdir(libdir, sizeof(libdir));

    pid_t pid = fork();
    if (pid < 0) {
        pty_set_error("fork: %s", strerror(errno));
        close(master);
        close(slave);
        return -1;
    }

    if (pid == 0) {
        close(master);
        pty_login_tty(slave);
        _close_inherited_fds();
        apply_env(envp);
        pty_exec_child(argv, ld_preload, libdir); // no retorna
    }

    // Padre: conserva master en modo no bloqueante y cierra su copia del slave.
    close(slave);
    session->master_fd = master;
    session->child_pid = pid;

    int flags = fcntl(master, F_GETFL, 0);
    if (flags >= 0) {
        fcntl(master, F_SETFL, flags | O_NONBLOCK);
    }

    return 0;
}
