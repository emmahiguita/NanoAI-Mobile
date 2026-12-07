/*
 * nanoshell_task_registry.h — Registro seguro de tareas activas del worker.
 *
 * Garantiza ownership por taskId: reserva antes de fork(), asocia el PID real,
 * evita reciclar PIDs durante waitpid() y permite cancelación (SIGTERM->SIGKILL).
 */

#pragma once
#ifndef NANOSHELL_TASK_REGISTRY_H
#define NANOSHELL_TASK_REGISTRY_H

#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

/** Reserva un slot por task_id antes de fork(). Retorna 1 ok, 0 lleno, -1 duplicado/inválido. */
int nanoshell_task_reserve(const char* task_id);

/** Asocia pid al slot reservado; aplica SIGKILL inmediato si ya se pidió cancelación. */
void nanoshell_task_register_pid(const char* task_id, pid_t pid);

/** Libera el slot de task_id tras publicar los archivos de salida. */
void nanoshell_task_unregister(const char* task_id);

/** Recolecta al hijo bajo mutex para no señalar un PID ya reciclado. */
pid_t nanoshell_task_reap_owned(pid_t pid, const char* task_id, int* status);

/** API pública: cancela la tarea activa asociada a task_id (SIGTERM -> SIGKILL). */
int nanoshell_worker_kill_task(const char* task_id);

#ifdef __cplusplus
}
#endif

#endif // NANOSHELL_TASK_REGISTRY_H
