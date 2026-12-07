/*
 * nanoshell_worker.c — Punto de entrada del worker (:nanoshell) con archivos IPC.
 *
 * Redirige toybox a libbusybox.so (bypass SELinux), reserva ownership por
 * task_id y publica stdout/stderr/rc de forma atómica (.tmp -> rename).
 */

#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "nanoshell_task_registry.h"
#include "util.h"

int nanoshell_spawn_task(
    const char* lib_path, const char* main_symbol,
    const char* const argv[], const char* const envp[],
    const char* ld_preload, const char* task_id,
    char** out_stdout, char** out_stderr,
    size_t* out_stdout_len, size_t* out_stderr_len
);

static void _write_atomic_file(const char* path, const char* data, size_t len) {
    char tmp[530];
    snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    FILE* f = fopen(tmp, "wb");
    if (!f) return;
    if (data && len > 0) fwrite(data, 1, len, f);
    fclose(f);
    rename(tmp, path);
}

// Qué hace: ejecuta un comando en el worker :nanoshell y publica out/err/rc en files_dir.
int nanoshell_worker_spawn(
    const char* binary_path, const char* const argv[],
    const char* const envp[], const char* ld_preload,
    const char* task_id, const char* files_dir
) {
    const char* eff_binary = binary_path;
    const char* eff_symbol = "main";
    const char* const* eff_argv = argv;
    char** busybox_argv = NULL;

    if (binary_path) {
        const char* base = strrchr(binary_path, '/');
        base = base ? base + 1 : binary_path;
        if (strcmp(base, "toybox") == 0) {
            int argc = count_argv(argv);
            busybox_argv = malloc(sizeof(char*) * (size_t)(argc + 1));
            if (busybox_argv) {
                busybox_argv[0] = (argc > 1 && argv[1]) ? (char*)argv[1] : "busybox";
                for (int i = 2; i < argc; i++) busybox_argv[i - 1] = (char*)argv[i];
                busybox_argv[argc > 1 ? argc - 1 : 1] = NULL;
                eff_binary = NULL;
                eff_symbol = "busybox_main";
                eff_argv = (const char* const*)busybox_argv;
            }
        }
    }

    char* out_s = NULL;
    char* err_s = NULL;
    size_t out_len = 0, err_len = 0;
    const int reserved = nanoshell_task_reserve(task_id);
    int rc;

    if (reserved < 0) {
        rc = -1;
        err_s = strdup("Worker task uniqueness violation; execution was not started");
        err_len = err_s ? strlen(err_s) : 0;
    } else if (reserved == 0) {
        rc = 75;
        err_s = strdup("Worker capacity reached; execution was not started");
        err_len = err_s ? strlen(err_s) : 0;
    } else {
        rc = nanoshell_spawn_task(eff_binary, eff_symbol, eff_argv, envp,
                                  ld_preload, task_id,
                                  &out_s, &err_s, &out_len, &err_len);
    }
    free(busybox_argv);

    if (task_id && task_id[0] && files_dir && files_dir[0]) {
        char out_path[512], err_path[512], rc_path[512], rc_str[32];
        snprintf(out_path, sizeof(out_path), "%s/worker_out_%s", files_dir, task_id);
        snprintf(err_path, sizeof(err_path), "%s/worker_err_%s", files_dir, task_id);
        snprintf(rc_path, sizeof(rc_path), "%s/worker_rc_%s", files_dir, task_id);
        int rc_n = snprintf(rc_str, sizeof(rc_str), "%d", rc);
        _write_atomic_file(out_path, out_s, out_len);
        _write_atomic_file(err_path, err_s, err_len);
        _write_atomic_file(rc_path, rc_str, rc_n > 0 ? (size_t)rc_n : 0);
    }

    free(out_s);
    free(err_s);
    if (reserved > 0) nanoshell_task_unregister(task_id);
    return rc;
}
