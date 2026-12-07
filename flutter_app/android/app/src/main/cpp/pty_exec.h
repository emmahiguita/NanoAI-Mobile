/*
 * pty_exec.h — Preparación de entorno y ejecución del binario hijo PTY.
 *
 * Encapsula la resolución de nativeLibraryDir, normalización de LD_PRELOAD y
 * LD_LIBRARY_PATH, execve directo / vía linker64 y fallback dlopen+main().
 */

#pragma once
#ifndef PTY_EXEC_H
#define PTY_EXEC_H

#ifdef __cplusplus
extern "C" {
#endif

#include <stddef.h>

/**
 * Resuelve el directorio de librerías nativas donde vive libnanoshell.so.
 * Debe invocarse ANTES de fork() en procesos multihilo (Flutter/ART) para
 * evitar llamadas a fopen/malloc no async-signal-safe dentro del hijo.
 */
void pty_find_own_libdir(char* out, size_t out_sz);

/**
 * Ejecuta el binario indicado por argv[0] dentro del proceso hijo PTY ya
 * conectado al slave. No retorna nunca (termina con _exit).
 *
 * @param argv               argumentos del binario (argv[0] = ruta al ejecutable)
 * @param ld_preload         nombre o ruta de la librería preload (ej. "libnanoroot.so"), o NULL
 * @param precomputed_libdir directorio nativo resuelto antes de fork(), o NULL
 */
__attribute__((noreturn))
void pty_exec_child(const char* const argv[],
                    const char* ld_preload,
                    const char* precomputed_libdir);

#ifdef __cplusplus
}
#endif

#endif // PTY_EXEC_H
