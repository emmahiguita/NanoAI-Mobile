/*
 * nanoroot_path.h — Traducción de rutas virtuales/Termux al sandbox NanoAI.
 *
 * Separa toda la manipulación de rutas (redirección, virtualización de cwd,
 * reescritura de argv y resolución de wrappers como xkbcomp) de los intercepts
 * de syscalls y execve.
 */

#pragma once
#ifndef NANOROOT_PATH_H
#define NANOROOT_PATH_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Traduce una ruta absoluta POSIX o prefijo Termux hacia g_nanoroot_prefix.
 * @return 1 si fue redirigida (escrita en out), 0 si pasa intacta, -1 overflow.
 */
int nanoroot_redirect_path(const char* path, char* out, size_t out_size);

/**
 * Convierte una ruta real del sandbox en su vista virtual (ej. .../files/nano/home -> /home).
 */
const char* nanoroot_real_to_virtual(const char* real_path);

/**
 * Normaliza léxicamente una ruta virtual resolviendo '.' y '..'.
 */
void nanoroot_normalize_vpath(const char* in, char* out, size_t out_sz);

/**
 * Reemplaza todas las apariciones de TERMUX_PREFIX dentro de una cadena (argv/popen).
 * @return 1 si hubo al menos un reemplazo en out, 0 en caso contrario.
 */
int nanoroot_rewrite_termux_refs(const char* in, char* out, size_t out_size);

/**
 * Aplica nanoroot_rewrite_termux_refs() a cada elemento de argv.
 * Retorna NULL si ningún argumento requirió reescritura.
 */
char** nanoroot_rewrite_argv(char* const argv[]);

/**
 * Libera el arreglo retornado por nanoroot_rewrite_argv().
 */
void nanoroot_free_rewritten_argv(char** rewritten, char* const original[]);

/**
 * Resuelve la ruta final de un ejecutable (redirect_path + wrapper /bin/xkbcomp -> xkbcomp.real).
 */
const char* nanoroot_resolve_exec_target(const char* pathname,
                                         char* buf,
                                         size_t buf_sz);

#ifdef __cplusplus
}
#endif

#endif // NANOROOT_PATH_H
