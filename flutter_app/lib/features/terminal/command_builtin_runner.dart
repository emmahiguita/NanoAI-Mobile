import 'package:flutter/foundation.dart' show debugPrint;

import 'command_exec_ctx.dart';
import 'command_shell_runner.dart';
import 'ios_shell_interpreter.dart';
import 'terminal_types.dart';

/// Ejecuta comandos reales de toybox/host, scripts `source` y plugins registrados.
class CommandBuiltinRunner {
  const CommandBuiltinRunner._();

  static Future<void> runRealCommand(
    String name,
    List<String> args,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    if (x.shell != null && x.shell!.initialized) {
      final result = await x.shell!.toybox([name, ...args]);
      CommandShellRunner.emitShellResult(
        x,
        traceId: traceId,
        command: name,
        argv: [name, ...args],
        result: result,
        duration: started.elapsed,
        path: 'real_cmd_shell',
      );
      return;
    }
    if (!x.isAndroid &&
        (x.realFs?.supports(name) == true || x.realFs?.hasRealShell == true)) {
      await x.realFs!.run(name, args, out: x.out);
      if (name == 'cd') x.bashCwd.value = x.realFs!.cwd;
      return;
    }
    if (!x.isAndroid && IosShellInterpreter.supports(name, x.realFs)) {
      await IosShellInterpreter.runSingle(name, args, x);
      return;
    }
    x.out(
      x.isAndroid
          ? '$name: shell engine not initialized.'
          : '$name: no disponible (sin binarios en este host)',
      Ln.stderr,
    );
  }

  /// Ejecuta `source <ruta>` pasando la ruta como parámetro posicional `$1`.
  ///
  /// Evita la expansión de subshells (`$(...)`, backticks y `$VAR`) que ocurriría
  /// al interpolar la ruta dentro de comillas dobles en `ash -c`.
  static Future<void> runSource(List<String> args, CmdExecCtx x) async {
    if (args.isEmpty) {
      x.out('source: falta archivo', Ln.stderr);
      return;
    }
    if (x.shell != null && x.shell!.initialized) {
      final r = await x.shell!.toybox([
        'ash',
        '-c',
        r'source "$1"',
        '_',
        args[0],
      ]);
      x.shellOut(r);
      return;
    }
    x.out('source: shell engine not initialized.', Ln.stderr);
  }

  static Future<void> runRegisteredCommand(
    String name,
    List<String> args,
    CmdFn handler,
    CmdExecCtx x,
    String? traceId,
    Stopwatch started,
  ) async {
    try {
      final result = handler(args, x.ctx, x.out, x.after);
      if (result is Future) await result;
      x.audit?.event(
        'command.completed',
        layer: 'terminal',
        traceId: traceId,
        command: name,
        duration: started.elapsed,
        data: {'path': 'registry'},
      );
    } on Object catch (e, st) {
      x.audit?.event(
        'command.error',
        layer: 'terminal',
        traceId: traceId,
        command: name,
        duration: started.elapsed,
        error: e,
        stackTrace: st,
        data: {'path': 'registry'},
      );
      debugPrint('[terminal] Error en comando "$name": $e\n$st');
      x.out('$name: error interno — $e', Ln.stderr);
    }
  }
}
