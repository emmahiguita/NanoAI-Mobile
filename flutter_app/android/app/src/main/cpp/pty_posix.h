/*
 * pty_posix.h — Primitivas POSIX de pseudo-terminal (openpty, login_tty, I/O).
 *
 * Separa las operaciones de bajo nivel sobre descriptores PTY y señales del
 * lanzamiento/execve del proceso hijo (ver pty_exec.h y pty.c).
 */

#pragma once
#ifndef PTY_POSIX_H
#define PTY_POSIX_H

#include <stddef.h>
#include <termios.h>
#include <sys/ioctl.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Devuelve el último mensaje de error registrado por pty_open_pair / pty_spawn.
 * Buffer estático interno; no debe liberarse.
 */
const char* pty_last_error(void);

/**
 * Registra un mensaje de error formateado en el buffer interno de PTY.
 */
void pty_set_error(const char* fmt, ...);

/**
 * Abre un par master/slave PTY usando primitivas POSIX (posix_openpt,
 * grantpt, unlockpt, ptsname, open) porque bionic/Android no incluye openpty().
 * También configura el tamaño inicial de ventana si ws != NULL.
 * Retorna 0 en éxito, -1 en error (detalle en pty_last_error()).
 */
int pty_open_pair(int* master_out, int* slave_out,
                  char* slave_name_out, size_t name_sz,
                  struct winsize* ws);

/**
 * Convierte el descriptor slave en el terminal controlador del proceso hijo:
 * crea nueva sesión (setsid), asigna TIOCSCTTY y redirige stdin/stdout/stderr.
 */
void pty_login_tty(int slave_fd);

#ifdef __cplusplus
}
#endif

#endif // PTY_POSIX_H
