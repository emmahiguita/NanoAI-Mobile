/*
 * nanoshell.c — Ejecución de binarios no-interactivos en sandbox Android.
 *
 * Coordina fork + captura concurrente de pipes (nanoshell_pipe.c), registro
 * de tareas (nanoshell_task_registry.c), precarga/namespaces (nanoshell_preload.c)
 * y resolución de entry ELF/ARM64 (nanoshell_elf.c).
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "nanoshell_elf.h"
#include "nanoshell_pipe.h"
#include "nanoshell_preload.h"
#include "nanoshell_task_registry.h"
#include "util.h"

extern char** environ;
static char g_last_error[512] = {0};

const char* nanoshell_last_error(void) { return g_last_error; }
void nanoshell_free_string(char* str) { free(str); }

// Qué hace: ejecuta el binario en el hijo (execve -> linker64 -> dlopen+main/e_entry).
__attribute__((noreturn))
static void _run_child(const char* lib_path, const char* main_symbol,
                       const char* const argv[], const char* const envp[],
                       const char* ld_preload) {
    apply_env(envp);
    nanoshell_apply_child_cwd();

    if (ld_preload && ld_preload[0]) setenv("LD_PRELOAD", ld_preload, 1);

    if (lib_path && lib_path[0]) {
        execve(lib_path, (char* const*)argv, environ);
        nanoshell_exec_via_linker64(lib_path, argv);
        fprintf(stderr, "nanoshell: execve(%s) fallo: %s -- usando dlopen\n",
                lib_path, strerror(errno));
    }

    if (ld_preload && ld_preload[0]) {
        if (!dlopen(ld_preload, RTLD_NOW | RTLD_GLOBAL)) {
            fprintf(stderr, "nanoshell: dlopen(%s) warning: %s\n", ld_preload, dlerror());
        }
        const char* rootfs = getenv("NANO_ROOTFS");
        if (rootfs && rootfs[0]) {
            char libdir[512], canon[PATH_MAX];
            snprintf(libdir, sizeof(libdir), "%s/lib", rootfs);
            nanoshell_preload_rootfs_libs(realpath(libdir, canon) ? canon : libdir);
        }
    }

    char dl_real[PATH_MAX];
    const char* dl_path = lib_path ? lib_path : "libbusybox.so";
    if (lib_path && lib_path[0] == '/' && realpath(lib_path, dl_real)) dl_path = dl_real;

    void* handle = nanoshell_dlopen_rootfs(dl_path);
    if (!handle) {
        fprintf(stderr, "nanoshell: dlopen(%s) failed: %s\n", dl_path, dlerror());
        _exit(127);
    }

    typedef int (*main_fn)(int, char**, char**);
    typedef int (*lbb_main_fn)(char**);
    main_fn entry = (main_fn)dlsym(handle, main_symbol);
    lbb_main_fn lbb_entry = !entry ? (lbb_main_fn)dlsym(handle, "lbb_main") : NULL;
    if (!entry && !lbb_entry) entry = (main_fn)dlsym(handle, "main");
    if (!entry && !lbb_entry) entry = (main_fn)dlsym(handle, "_main");

    int use_stack = 0;
    void* stack_entry = NULL;
    if (!entry && !lbb_entry) {
        stack_entry = nanoshell_resolve_elf_entry(handle, lib_path);
        if (stack_entry) use_stack = 1;
    }
    if (!entry && !lbb_entry && !stack_entry) {
        fprintf(stderr, "nanoshell: dlsym(%s or main) failed: %s\n", main_symbol, dlerror());
        dlclose(handle);
        _exit(127);
    }

    int argc = count_argv(argv);
    char** m_argv = malloc(sizeof(char*) * (size_t)(argc + 1));
    if (!m_argv) _exit(126);
    for (int i = 0; i < argc; i++) {
        m_argv[i] = strdup(argv[i]);
        if (!m_argv[i]) _exit(126);
    }
    m_argv[argc] = NULL;

    apply_rlimit_as();
    int rc = 0;
    if (lbb_entry) {
        rc = lbb_entry(m_argv);
    } else if (use_stack) {
#if defined(__aarch64__)
        nanoshell_call_stack_entry(stack_entry, argc, m_argv);
        _exit(0);
#else
        rc = ((main_fn)stack_entry)(argc, m_argv, (char**)envp);
#endif
    } else {
        rc = entry(argc, m_argv, (char**)envp);
    }

    for (int i = 0; i < argc; i++) free(m_argv[i]);
    free(m_argv);
    dlclose(handle);
    _exit(rc);
}

// Qué hace: fork + pipes stdout/stderr + espera con ownership por task_id.
int nanoshell_spawn_task(
    const char* lib_path, const char* main_symbol,
    const char* const argv[], const char* const envp[],
    const char* ld_preload, const char* task_id,
    char** out_stdout, char** out_stderr,
    size_t* out_stdout_len, size_t* out_stderr_len
) {
    *out_stdout = NULL;
    *out_stderr = NULL;
    if (out_stdout_len) *out_stdout_len = 0;
    if (out_stderr_len) *out_stderr_len = 0;
    g_last_error[0] = '\0';

    if (!argv || !argv[0]) { snprintf(g_last_error, sizeof(g_last_error), "NULL argv"); return -1; }

    int out_pipe[2], err_pipe[2];
    if (pipe(out_pipe) < 0) { snprintf(g_last_error, sizeof(g_last_error), "pipe(out): %s", strerror(errno)); return -1; }
    if (pipe(err_pipe) < 0) {
        snprintf(g_last_error, sizeof(g_last_error), "pipe(err): %s", strerror(errno));
        close(out_pipe[0]); close(out_pipe[1]); return -1;
    }

    pid_t pid = fork();
    if (pid < 0) {
        snprintf(g_last_error, sizeof(g_last_error), "fork: %s", strerror(errno));
        close(out_pipe[0]); close(out_pipe[1]);
        close(err_pipe[0]); close(err_pipe[1]);
        return -1;
    }

    if (pid == 0) {
        setpgid(0, 0);
        close(out_pipe[0]); close(err_pipe[0]);
        dup2(out_pipe[1], STDOUT_FILENO);
        dup2(err_pipe[1], STDERR_FILENO);
        close(out_pipe[1]); close(err_pipe[1]);
        nanoshell_close_inherited_fds();
        _run_child(lib_path, main_symbol, argv, envp, ld_preload);
    }

    setpgid(pid, pid);
    if (task_id && task_id[0]) nanoshell_task_register_pid(task_id, pid);
    close(out_pipe[1]); close(err_pipe[1]);

    if (nanoshell_collect_pipes(out_pipe[0], err_pipe[0],
                                out_stdout, out_stderr,
                                out_stdout_len, out_stderr_len) < 0) {
        close(out_pipe[0]); close(err_pipe[0]);
        kill(-pid, SIGKILL); kill(pid, SIGKILL);
        int st = 0;
        nanoshell_task_reap_owned(pid, task_id, &st);
        return -1;
    }
    close(out_pipe[0]); close(err_pipe[0]);

    int status = 0;
    pid_t reaped = nanoshell_task_reap_owned(pid, task_id, &status);
    if (reaped != pid) return -1;
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    return -1;
}

int nanoshell_spawn_busybox(const char* const argv[], const char* const envp[],
                            char** out_stdout, char** out_stderr) {
    return nanoshell_spawn_task(NULL, "busybox_main", argv, envp, NULL, NULL,
                                out_stdout, out_stderr, NULL, NULL);
}

int nanoshell_spawn_generic(const char* binary_path, const char* const argv[],
                            const char* const envp[], const char* ld_preload,
                            char** out_stdout, char** out_stderr) {
    return nanoshell_spawn_task(binary_path, "main", argv, envp, ld_preload, NULL,
                                out_stdout, out_stderr, NULL, NULL);
}
