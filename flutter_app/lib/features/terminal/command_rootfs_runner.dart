import 'dart:io';

import 'command_exec_ctx.dart';
import 'command_shell_runner.dart';
import 'terminal_types.dart';

/// Ejecución directa de `bash`, `toybox` y binarios resueltos en el PATH del rootfs.
class CommandRootfsRunner {
  const CommandRootfsRunner._();

  /// Ejecuta `bash` (real en rootfs o fallback `ash`) o `toybox` directo.
  static Future<bool> tryRunBashOrToybox(
    String name,
    List<String> args,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    final shell = x.shell;
    if (shell == null || !shell.initialized) return false;
    if (name == 'bash') {
      return _runBash(args, x, traceId, started);
    }
    if (name == 'toybox') {
      final result = await shell.toybox(args);
      CommandShellRunner.emitShellResult(
        x,
        traceId: traceId,
        command: 'toybox',
        argv: args,
        result: result,
        duration: started.elapsed,
        path: 'toybox',
      );
      return true;
    }
    return false;
  }

  static Future<bool> _runBash(
    List<String> args,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    final shell = x.shell!;
    final usrDir = shell.usrDir;
    final primaryBash = usrDir != null ? '$usrDir/bin/bash' : null;
    final fallbackRoot = x.rootfs?.usrDir ?? usrDir;
    final secondaryBash =
        fallbackRoot != null ? '$fallbackRoot/bin/bash' : null;
    final baseBash = shell.baseDir != null ? '${shell.baseDir}/bash' : null;
    final resolvedBash =
        (primaryBash != null && File(primaryBash).existsSync())
        ? primaryBash
        : ((secondaryBash != null && File(secondaryBash).existsSync())
              ? secondaryBash
              : ((baseBash != null && File(baseBash).existsSync())
                  ? baseBash
                  : null));

    if (args.isEmpty && x.openPty != null) {
      final targetBin =
          resolvedBash ??
          (usrDir != null && File('$usrDir/bin/sh').existsSync()
              ? '$usrDir/bin/sh'
              : 'bash');
      await x.openPty!([targetBin]);
      return true;
    }
    if (resolvedBash != null) {
      x.out('[bash] ${args.join(' ')}', Ln.system);
      final r = await shell.execRootfs(resolvedBash, args);
      CommandShellRunner.emitShellResult(
        x,
        traceId: traceId,
        command: resolvedBash,
        result: r,
        duration: started.elapsed,
        path: 'bash_real',
      );
      return true;
    }
    final shellCmd = args.isNotEmpty ? args.join(' ') : '-i';
    x.out('[ash] $shellCmd', Ln.system);
    final r = await shell.toybox(['ash', '-c', shellCmd]);
    CommandShellRunner.emitShellResult(
      x,
      traceId: traceId,
      command: shellCmd,
      result: r,
      duration: started.elapsed,
      path: 'bash_ash_fallback',
    );
    return true;
  }

  /// Resuelve binarios instalados en `$usrDir/{bin,bin/applets,sbin}`.
  static Future<bool> tryRunRootfsPathBinary(
    String name,
    List<String> args,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    final shell = x.shell;
    if (shell == null || !shell.initialized) return false;
    final usrDir = shell.usrDir ?? x.rootfs?.usrDir;
    if (usrDir == null) return false;
    for (final candidate in [
      '$usrDir/bin/$name',
      '$usrDir/bin/applets/$name',
      '$usrDir/sbin/$name',
    ]) {
      if (!File(candidate).existsSync()) continue;
      final r = await shell.execRootfs(
        candidate,
        args,
        ldPreload: 'libnanoroot.so',
      );
      CommandShellRunner.emitShellResult(
        x,
        traceId: traceId,
        command: candidate,
        result: r,
        duration: started.elapsed,
        path: 'rootfs_path_resolution',
      );
      return true;
    }
    return false;
  }
}
