import 'dart:io';

import '../../features/terminal/i_bin_executor.dart';
import '../../features/terminal/terminal_types.dart' show ShellResult;

/// Resuelve ejecutables para el worker nativo, cuyo execve recibe una ruta.
abstract final class LinuxWorkerCommand {
  /// Comparte resolución entre las llamadas del agente y las operaciones MCP.
  static Future<ShellResult> run(
    IBinExecutor executor,
    String executable,
    List<String> arguments, {
    Map<String, String>? environment,
    Duration? timeout,
  }) async {
    if (!executor.initialized) await executor.init();
    final env = environment ?? const <String, String>{};
    final usr = executor.usrDir;
    final cwd = env['NANO_CWD'];
    final defaults = [
      if (usr != null) ...['$usr/bin', '$usr/bin/applets', '$usr/sbin'],
      '/system/bin',
      '/system/xbin',
    ];
    final candidates = executable.startsWith('/')
        ? [
            executable,
            if (usr != null && executable.startsWith('/usr/'))
              '$usr${executable.substring(4)}',
            if (usr != null) '$usr$executable',
          ]
        : executable.contains('/')
        ? [
            if (cwd != null && cwd.startsWith('/')) '$cwd/$executable',
            if (cwd != null && cwd.startsWith('/') && usr != null)
              '$usr$cwd/$executable',
            if (cwd == null && executor.baseDir != null)
              '${executor.baseDir}${usr == null ? '' : '/home'}/$executable',
          ]
        : [
            for (final entry in env['PATH']?.split(':') ?? defaults)
              if (entry.startsWith('/')) '$entry/$executable',
          ];
    for (final candidate in candidates) {
      if (!await File(candidate).exists()) continue;
      return executor.execRootfs(
        candidate,
        arguments,
        env: environment,
        ldPreload: usr != null && candidate.startsWith('$usr/')
            ? 'libnanoroot.so'
            : null,
        timeout: timeout,
      );
    }
    return ShellResult(
      stdout: '',
      stderr: 'Ejecutable no encontrado en el entorno Nano: $executable',
      exitCode: 127,
    );
  }
}
