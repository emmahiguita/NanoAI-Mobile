/*
 * nanoshell_task_registry.c — Ownership y cancelación de tareas del worker.
 */

#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "nanoshell_task_registry.h"

#define MAX_ACTIVE_WORKER_TASKS 64

typedef struct {
    char task_id[128];
    pid_t pid;
    int in_use;
    int cancel_requested;
} ActiveWorkerTask;

static ActiveWorkerTask g_tasks[MAX_ACTIVE_WORKER_TASKS];
static pthread_mutex_t g_tasks_mutex = PTHREAD_MUTEX_INITIALIZER;

// Qué hace: reserva slot antes de fork() para evitar hijos sin dueño si está lleno.
int nanoshell_task_reserve(const char* task_id) {
    if (!task_id || !task_id[0] || strlen(task_id) >= 128) return -1;
    pthread_mutex_lock(&g_tasks_mutex);
    int free_slot = -1;
    for (int i = 0; i < MAX_ACTIVE_WORKER_TASKS; i++) {
        if (g_tasks[i].in_use && strcmp(g_tasks[i].task_id, task_id) == 0) {
            pthread_mutex_unlock(&g_tasks_mutex);
            return -1;
        }
        if (!g_tasks[i].in_use && free_slot < 0) free_slot = i;
    }
    if (free_slot >= 0) {
        memset(&g_tasks[free_slot], 0, sizeof(ActiveWorkerTask));
        strcpy(g_tasks[free_slot].task_id, task_id);
        g_tasks[free_slot].in_use = 1;
    }
    pthread_mutex_unlock(&g_tasks_mutex);
    return free_slot >= 0 ? 1 : 0;
}

// Qué hace: registra el PID del hijo y ejecuta cancelación diferida si ya llegó.
void nanoshell_task_register_pid(const char* task_id, pid_t pid) {
    if (!task_id || !task_id[0]) return;
    pthread_mutex_lock(&g_tasks_mutex);
    for (int i = 0; i < MAX_ACTIVE_WORKER_TASKS; i++) {
        ActiveWorkerTask* task = &g_tasks[i];
        if (task->in_use && strcmp(task->task_id, task_id) == 0) {
            task->pid = pid;
            if (task->cancel_requested) {
                kill(-pid, SIGKILL);
                kill(pid, SIGKILL);
            }
            break;
        }
    }
    pthread_mutex_unlock(&g_tasks_mutex);
}

void nanoshell_task_unregister(const char* task_id) {
    if (!task_id || !task_id[0]) return;
    pthread_mutex_lock(&g_tasks_mutex);
    for (int i = 0; i < MAX_ACTIVE_WORKER_TASKS; i++) {
        if (g_tasks[i].in_use && strcmp(g_tasks[i].task_id, task_id) == 0) {
            memset(&g_tasks[i], 0, sizeof(ActiveWorkerTask));
            break;
        }
    }
    pthread_mutex_unlock(&g_tasks_mutex);
}

// Qué hace: espera la salida del hijo sin polling y limpia task->pid bajo mutex sin races de PID.
// Cómo: usa waitid(WEXITED | WNOWAIT) para bloquear pasivamente sin cosechar el zombie aún;
// luego toma g_tasks_mutex, anula task->pid = 0 y ejecuta waitpid(0) inmediato.
// Por qué: elimina el polling usleep(10000) (100 wakeups/s) manteniendo 100% seguridad contra PID reuse.
pid_t nanoshell_task_reap_owned(pid_t pid, const char* task_id, int* status) {
    if (!task_id || !task_id[0]) {
        pid_t r;
        do { r = waitpid(pid, status, 0); } while (r < 0 && errno == EINTR);
        return r;
    }
    siginfo_t si;
    int wait_rc;
    do {
        memset(&si, 0, sizeof(si));
        wait_rc = waitid(P_PID, (id_t)pid, &si, WEXITED | WNOWAIT);
    } while (wait_rc < 0 && errno == EINTR);

    pthread_mutex_lock(&g_tasks_mutex);
    for (int i = 0; i < MAX_ACTIVE_WORKER_TASKS; i++) {
        if (g_tasks[i].in_use && strcmp(g_tasks[i].task_id, task_id) == 0) {
            g_tasks[i].pid = 0;
            break;
        }
    }
    pid_t r;
    do { r = waitpid(pid, status, 0); } while (r < 0 && errno == EINTR);
    pthread_mutex_unlock(&g_tasks_mutex);
    return r;
}

// Qué hace: cancela una tarea activa (SIGTERM los primeros 200ms, luego SIGKILL).
int nanoshell_worker_kill_task(const char* task_id) {
    if (!task_id || !task_id[0]) return -1;
    int observed = 0;
    for (int attempt = 0; attempt < 220; attempt++) {
        int found = 0;
        pthread_mutex_lock(&g_tasks_mutex);
        for (int i = 0; i < MAX_ACTIVE_WORKER_TASKS; i++) {
            ActiveWorkerTask* task = &g_tasks[i];
            if (!task->in_use || strcmp(task->task_id, task_id) != 0) continue;
            found = observed = 1;
            task->cancel_requested = 1;
            if (task->pid > 1) {
                int sig = attempt >= 20 ? SIGKILL : SIGTERM;
                kill(-task->pid, sig);
                kill(task->pid, sig);
            }
            break;
        }
        pthread_mutex_unlock(&g_tasks_mutex);
        if (!found) return observed ? 1 : 0;
        usleep(10000);
    }
    return 0;
}
