import 'dart:io';

import '../host/host_process.dart';
import 'linux_execution_backend.dart';

/// Backend [LinuxExecutionBackend] para escritorio (sin rootfs Android).
///
/// **QUÉ HACE:** Adapta [HostProcess] al contrato tipado que consumen el
/// Terminal y la automatización.
/// **CÓMO FUNCIONA:** Ejecuta binarios con argumentos; si llega `sh -c` o
/// `bash -c`, delega en el shell nativo (PowerShell o bash).
/// **POR QUÉ:** En Windows `ShellExecutor`/toybox no existe y el router de
/// capacidades marcaba Linux como no disponible.
class DesktopLinuxExecutionBackend implements LinuxExecutionBackend {
  DesktopLinuxExecutionBackend({HostProcess? process})
    : _process = process ?? const HostProcess();

  final HostProcess _process;

  @override
  bool get isAvailable =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  Future<LinuxExecutionResult> execute(LinuxExecutionRequest request) async {
    final started = DateTime.now();
    final shellCall = const {'sh', 'bash', '/bin/sh', '/bin/bash'}
            .contains(request.executable.toLowerCase()) &&
        request.arguments.length >= 2 &&
        (request.arguments.first == '-c' || request.arguments.first == '-lc');
    final result = shellCall
        ? await _process.run(
            request.arguments.last,
            const [],
            cwd: request.cwd,
            environment: request.environment,
            timeout: request.timeout ?? const Duration(seconds: 60),
            shell: true,
          )
        : await _process.run(
            request.executable,
            request.arguments,
            cwd: request.cwd,
            environment: request.environment,
            timeout: request.timeout ?? const Duration(seconds: 60),
          );
    return LinuxExecutionResult(
      exitCode: result.exitCode,
      stdout: result.stdout,
      stderr: result.stderr,
      duration: DateTime.now().difference(started),
    );
  }
}
