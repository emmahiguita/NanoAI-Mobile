import 'command_builtin_runner.dart';
import 'command_exec_ctx.dart';
import 'command_rootfs_runner.dart';
import 'command_shell_runner.dart';
import 'terminal_types.dart';

export 'command_exec_ctx.dart';

/// Ejecuta una línea de comando cruda a través del pipeline completo:
/// PTY → historial → dispatcher → `!shell` → operadores shell → comandos reales
/// → registro de plugins → resolución PATH del rootfs → fallback NanoAI.
class CommandExecutor {
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static const Set<String> _naturalGreetings = {
    'hola',
    'buenas',
    'hi',
    'hello',
    'hey',
    'ayuda',
    'help',
    'info',
    'gracias',
  };

  static Future<void> execute(String raw, CmdExecCtx x) async {
    final traceId = x.audit?.nextTraceId('cmd');
    final started = Stopwatch()..start();
    x.audit?.event(
      'command.input',
      layer: 'terminal',
      traceId: traceId,
      command: raw,
      data: {'ptyActive': x.ptyActive},
    );

    if (await CommandShellRunner.tryHandlePty(raw, x, traceId)) return;

    x.out(x.ps1 + raw, Ln.prompt);
    final cmd = raw.trim();
    if (cmd.isEmpty) return;
    x.history.add(cmd);
    x.historyIndex.value = -1;
    x.input.clear();
    x.saveToNoar(cmd, x.tagFor(cmd));

    if (cmd == 'exit' || cmd == 'logout') {
      x.audit?.event(
        'command.exit',
        layer: 'terminal',
        traceId: traceId,
        command: cmd,
      );
      x.out('— Sesion finalizada ($cmd) —', Ln.system);
      return;
    }

    if (x.dispatcher != null && !x.hasShellOps(cmd)) {
      final parts = cmd.split(_whitespacePattern);
      if (parts.isNotEmpty &&
          x.dispatcher!.dispatch(
            parts[0],
            parts.length > 1 ? parts.sublist(1) : <String>[],
            traceId: traceId,
          )) {
        x.audit?.event(
          'command.completed',
          layer: 'terminal',
          traceId: traceId,
          command: cmd,
          duration: started.elapsed,
          data: {'path': 'dispatcher'},
        );
        return;
      }
    }

    if (await CommandShellRunner.tryRunBangShell(cmd, x, traceId, started)) {
      return;
    }
    if (await CommandShellRunner.tryRunShellOps(cmd, x, traceId, started)) {
      return;
    }

    var parts = x.tokenize(cmd);
    if (parts.isNotEmpty && x.ctx.aliases.containsKey(parts[0])) {
      parts = x.tokenize(x.ctx.aliases[parts[0]]!);
    }
    if (parts.isEmpty) return;
    final name = parts[0], args = parts.sublist(1);

    if (await CommandRootfsRunner.tryRunBashOrToybox(
      name,
      args,
      x,
      traceId,
      started,
    )) {
      return;
    }

    if (realCommands.contains(name)) {
      await CommandBuiltinRunner.runRealCommand(
        name,
        args,
        x,
        traceId,
        started,
      );
      return;
    }

    if (!x.isAndroid && x.realFs?.supports(name) == true) {
      await x.realFs!.run(name, args, out: x.out);
      if (name == 'cd') x.bashCwd.value = x.realFs!.cwd;
      return;
    }

    if (name == 'source') {
      await CommandBuiltinRunner.runSource(args, x);
      return;
    }

    if (name.startsWith('@') && x.cmds.containsKey('nano')) {
      x.cmds['nano']!([name.substring(1), ...args], x.ctx, x.out, x.after);
      return;
    }

    final handler = x.cmds[name];
    if (handler != null) {
      await CommandBuiltinRunner.runRegisteredCommand(
        name,
        args,
        handler,
        x,
        traceId,
        started,
      );
      return;
    }

    if (await CommandRootfsRunner.tryRunRootfsPathBinary(
      name,
      args,
      x,
      traceId,
      started,
    )) {
      return;
    }

    final isNaturalLanguage =
        cmd.contains(' ') ||
        _naturalGreetings.contains(name.toLowerCase()) ||
        raw.length > 25;
    if (isNaturalLanguage && x.cmds.containsKey('ai')) {
      x.out('[NanoAI] Procesando solicitud en lenguaje natural...', Ln.system);
      x.cmds['ai']!([raw], x.ctx, x.out, x.after);
      return;
    }

    x.audit?.event(
      'command.not_found',
      layer: 'terminal',
      traceId: traceId,
      command: name,
      duration: started.elapsed,
    );
    x.out('$name: comando no reconocido.', Ln.warn);
    x.out('💡 Opciones disponibles:', Ln.info);
    x.out('  • Escribe "help" para ver comandos del sistema.', Ln.info);
    x.out('  • Escribe "ai $raw" para consultar al modelo neuronal.', Ln.info);
  }
}
