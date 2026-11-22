import 'dart:async';
import 'dart:io';

import '../../features/terminal/terminal_types.dart';
import 'nano_runtime_api.dart';

/// Espera adaptativa y recolección de artefactos de salida del proceso
/// `:nanoshell` (`NanoshellWorkerService`).
///
/// Reemplaza el sondeo fijo de 200 ms por un backoff progresivo (`15 ms` en las
/// primeras 5 comprobaciones, `40 ms` en las siguientes 10 y `150 ms` después),
/// reduciendo la latencia de herramientas rápidas (~15-30 ms en lugar de 200 ms)
/// sin saturar el hilo de E/S en tareas largas.
class WorkerTaskWaiter {
  const WorkerTaskWaiter._();

  /// Espera a que aparezca `worker_rc_<taskId>` hasta `timeout`, recoge
  /// `stdout`/`stderr`/`exitCode` y limpia los archivos temporales.
  /// En caso de timeout, solicita `workerKillTask(taskId)` para cancelar
  /// únicamente el grupo de procesos de esa tarea.
  static Future<ShellResult> waitAndCollect({
    required String baseDir,
    required String taskId,
    required Duration timeout,
  }) async {
    final outF = File('$baseDir/worker_out_$taskId');
    final errF = File('$baseDir/worker_err_$taskId');
    final rcF = File('$baseDir/worker_rc_$taskId');
    final deadline = DateTime.now().add(timeout);
    var checks = 0;

    while (DateTime.now().isBefore(deadline)) {
      if (rcF.existsSync()) break;
      final waitMs = checks < 5
          ? 15
          : checks < 15
              ? 40
              : 150;
      checks++;
      await Future<void>.delayed(Duration(milliseconds: waitMs));
    }

    if (!rcF.existsSync()) {
      final killed = await NanoRuntimeApi.instance.workerKillTask(taskId);
      _cleanupFiles(outF, errF, rcF);
      return ShellResult(
        stdout: '',
        stderr: killed
            ? 'worker timeout'
            : 'worker timeout (cancellation unconfirmed)',
        exitCode: -1,
      );
    }

    final rc = int.tryParse(rcF.readAsStringSync().trim()) ?? -1;
    final out = outF.existsSync() ? outF.readAsStringSync() : '';
    final err = errF.existsSync() ? errF.readAsStringSync() : '';
    _cleanupFiles(outF, errF, rcF);
    return ShellResult(stdout: out, stderr: err, exitCode: rc);
  }

  static void _cleanupFiles(File outF, File errF, File rcF) {
    try {
      if (outF.existsSync()) outF.deleteSync();
    } catch (_) {}
    try {
      if (errF.existsSync()) errF.deleteSync();
    } catch (_) {}
    try {
      if (rcF.existsSync()) rcF.deleteSync();
    } catch (_) {}
  }
}
