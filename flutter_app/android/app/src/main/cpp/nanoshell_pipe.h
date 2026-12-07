/*
 * nanoshell_pipe.h — Drenaje concurrente de pipes y helpers de ejecución linker64.
 */

#pragma once
#ifndef NANOSHELL_PIPE_H
#define NANOSHELL_PIPE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Drena stdout (out_fd) y stderr (err_fd) concurrentemente usando poll() para
 * evitar deadlocks cuando un pipe supera 64KB, con tope de 50MB por stream.
 * Retorna 0 en éxito, -1 en error de asignación de memoria.
 */
int nanoshell_collect_pipes(
    int out_fd,
    int err_fd,
    char** out_stdout,
    char** out_stderr,
    size_t* out_stdout_len,
    size_t* out_stderr_len
);

/**
 * Ejecuta binary_path a través de /system/bin/linker64 (trusted path SELinux),
 * descartando argv[0] si duplica el basename/ruta del binario.
 */
void nanoshell_exec_via_linker64(const char* binary_path, const char* const argv[]);

/**
 * Cierra descriptores heredados >= 3 hasta min(1024, max(_SC_OPEN_MAX, 256)).
 */
void nanoshell_close_inherited_fds(void);

/**
 * Aplica NANO_CWD (o HOME) en el proceso hijo con comportamiento fail-closed (_exit 127).
 */
void nanoshell_apply_child_cwd(void);

#ifdef __cplusplus
}
#endif

#endif // NANOSHELL_PIPE_H
