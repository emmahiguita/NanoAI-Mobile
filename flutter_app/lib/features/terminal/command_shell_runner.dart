import 'dart:convert';

import 'command_exec_ctx.dart';
import 'ios_shell_interpreter.dart';
import 'terminal_types.dart';

/// Ejecuta rutas de PTY, `!shell` y operadores compuestos de shell (`|`, `&&`).
class CommandShellRunner {
  const CommandShellRunner._();

  /// Emite telemetría estándar de ejecución de shell y publica la salida en UI.
  static void emitShellResult(
    CmdExecCtx x, {
    required String? traceId,
    required String command,
    required ShellResult result,
    required Duration duration,
    required String path,
    List<String>? argv,
  }) {
    x.audit?.event(
      'command.shell.result',
      layer: 'shell',
      traceId: traceId,
      command: command,
      argv: argv,
      exitCode: result.exitCode,
      duration: duration,
      data: {'path': path},
    );
    x.shellOut(result);
  }

  /// Gestiona entrada directa cuando hay una sesión PTY activa.
  static Future<bool> tryHandlePty(
    String raw,
    CmdExecCtx x,
    String? traceId,
  ) async {
    if (!x.ptyActive) return false;
    final cmd = raw.trim();
    if (cmd == 'exit' || cmd == 'logout' || cmd == '^D') {
      x.audit?.event(
        'command.pty.exit',
        layer: 'terminal',
        traceId: traceId,
        command: cmd,
      );
      await x.closePty();
      return true;
    }
    final pty = x.pty;
    if (pty == null) return true;
    x.audit?.event(
      'command.pty.write_line',
      layer: 'terminal',
      traceId: traceId,
      command: cmd,
      byteCount: raw.length + 1,
    );
    if (raw.isNotEmpty) pty.writeBytes(utf8.encode(raw));
    pty.writeBytes([0x0d]);
    return true;
  }

  /// Ejecuta comandos con prefijo `!` mediante `ash -c` con entorno rootfs.
  static Future<bool> tryRunBangShell(
    String cmd,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    if (!cmd.startsWith('!')) return false;
    final shellCmd = cmd.substring(1).trim();
    if (shellCmd.isEmpty) return true;
    if (shellCmd.startsWith('cd ') || shellCmd == 'cd') {
      _updateVirtualCwd(x, shellCmd);
      x.out('[ash] cd → ${x.bashCwd.value}', Ln.system);
    }
    if (x.shell != null && x.shell!.initialized) {
      x.out('[ash] $shellCmd', Ln.system);
      final extraEnv = x.rootfs?.isInstalled == true
          ? x.rootfsEnv(ldPreload: 'libnanoroot.so')
          : null;
      final result = await x.shell!.toybox([
        'ash',
        '-c',
        shellCmd,
      ], extraEnv: extraEnv);
      emitShellResult(
        x,
        traceId: traceId,
        command: shellCmd,
        result: result,
        duration: started.elapsed,
        path: 'bang',
      );
    } else if (!x.isAndroid && x.realFs?.hasRealShell == true) {
      await x.realFs!.runShell(shellCmd, out: x.out);
    } else if (!x.isAndroid) {
      await IosShellInterpreter.runLine(shellCmd, x);
    } else {
      x.out('! : shell no disponible (binarios no extraídos)', Ln.stderr);
    }
    return true;
  }

  static void _updateVirtualCwd(CmdExecCtx x, String shellCmd) {
    final target = shellCmd.length > 3 ? shellCmd.substring(3).trim() : '/';
    if (target == '..') {
      x.bashCwd.value = x.bashCwd.value == '/'
          ? '/'
          : x.bashCwd.value.substring(0, x.bashCwd.value.lastIndexOf('/'));
      if (x.bashCwd.value.isEmpty) x.bashCwd.value = '/';
    } else if (target.startsWith('/')) {
      x.bashCwd.value = target;
    } else if (target.isNotEmpty) {
      x.bashCwd.value = x.bashCwd.value == '/'
          ? '/$target'
          : '${x.bashCwd.value}/$target';
    }
  }

  /// Ejecuta líneas con pipes, redirecciones u operadores compuestos de shell.
  static Future<bool> tryRunShellOps(
    String cmd,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    if (!x.hasShellOps(cmd)) return false;
    if (!x.isAndroid && x.realFs?.hasRealShell == true) {
      await x.realFs!.runShell(cmd, out: x.out);
      return true;
    }
    if (!x.isAndroid) {
      await IosShellInterpreter.runLine(cmd, x);
      return true;
    }
    if (x.shell != null && x.shell!.initialized) {
      x.out('[ash] $cmd', Ln.system);
      final extraEnv = x.rootfs?.isInstalled == true
          ? x.rootfsEnv(ldPreload: 'libnanoroot.so')
          : null;
      final result = await x.shell!.toybox([
        'ash',
        '-c',
        cmd,
      ], extraEnv: extraEnv);
      emitShellResult(
        x,
        traceId: traceId,
        command: cmd,
        result: result,
        duration: started.elapsed,
        path: 'shell_ops',
      );
      return true;
    }
    x.out('sh: no disponible (sin rootfs ni shell del host)', Ln.stderr);
    return true;
  }
}
