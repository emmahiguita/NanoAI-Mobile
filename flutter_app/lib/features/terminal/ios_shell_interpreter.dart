import 'dart:io';

import 'command_exec_ctx.dart';
import 'ios_shell_helpers.dart';
import 'real_fs_shell.dart';
import 'terminal_types.dart';

/// QUÉ HACE: Intérprete POSIX nativo en Dart puro para la Terminal de iOS.
///
/// CÓMO FUNCIONA:
/// - Soporta encadenamiento (`&&`, `;`), redirección (`>`, `>>`) y tuberías (`|`)
///   sobre el sistema de archivos real de [RealFsShell] dentro del sandbox iOS.
/// - Implementa comandos de sistema ausentes en iOS (`uname`, `whoami`, `date`,
///   `env`, `which`, `curl` con `HttpClient`) y delega operaciones de archivos a `RealFsShell`.
///
/// POR QUÉ:
/// - iOS bloquea `fork`/`exec` de `/bin/sh` en aplicaciones de usuario. Este módulo
///   ofrece una terminal iOS 100% funcional sin binarios externos (< 170 líneas).
class IosShellInterpreter {
  const IosShellInterpreter._();

  static const Set<String> extraCommands = {
    'uname',
    'whoami',
    'date',
    'env',
    'which',
    'curl',
    'clear',
  };

  static bool supports(String name, RealFsShell? fs) =>
      extraCommands.contains(name) || (fs?.supports(name) ?? false);

  /// Ejecuta una línea con soporte de `;`, `&&`, `|` y `>` / `>>`.
  static Future<void> runLine(String rawLine, CmdExecCtx x) async {
    final segments = IosShellHelpers.splitTopLevel(rawLine, const ['&&', ';']);
    for (final seg in segments) {
      final line = seg.trim();
      if (line.isEmpty) continue;
      final ok = await _runRedirectOrPipe(line, x);
      if (!ok) break;
    }
  }

  static Future<bool> _runRedirectOrPipe(String line, CmdExecCtx x) async {
    final appendIdx = line.indexOf('>>');
    final writeIdx = appendIdx >= 0 ? -1 : line.indexOf('>');
    String cmdPart = line;
    String? redirectPath;
    var appendMode = false;

    if (appendIdx >= 0) {
      cmdPart = line.substring(0, appendIdx).trim();
      redirectPath = line.substring(appendIdx + 2).trim();
      appendMode = true;
    } else if (writeIdx >= 0) {
      cmdPart = line.substring(0, writeIdx).trim();
      redirectPath = line.substring(writeIdx + 1).trim();
    }

    final stages = IosShellHelpers.splitTopLevel(cmdPart, const ['|']);
    List<String>? pipedLines;
    var hadError = false;

    for (var i = 0; i < stages.length; i++) {
      final tokens = x.tokenize(stages[i].trim());
      if (tokens.isEmpty) continue;
      final name = tokens[0];
      final args = tokens.sublist(1);
      final isLast = i == stages.length - 1;
      final captured = <String>[];

      void sink(String text, Ln kind) {
        if (kind == Ln.stderr) {
          hadError = true;
          x.out(text, kind);
        } else if (!isLast || redirectPath != null) {
          captured.add(text);
        } else {
          x.out(text, kind);
        }
      }

      if (pipedLines != null && name == 'grep' && args.isNotEmpty) {
        final q = args.last;
        for (final l in pipedLines) {
          if (l.contains(q)) sink(l, Ln.stdout);
        }
      } else if (pipedLines != null && name == 'wc') {
        sink('${pipedLines.length} lines', Ln.stdout);
      } else if (pipedLines != null && (name == 'head' || name == 'tail')) {
        const n = 10;
        final slice = name == 'head'
            ? pipedLines.take(n)
            : pipedLines.skip((pipedLines.length - n).clamp(0, pipedLines.length));
        for (final l in slice) {
          sink(l, Ln.stdout);
        }
      } else {
        await runSingle(name, args, x, outOverride: sink);
      }
      pipedLines = captured;
    }

    if (redirectPath != null && redirectPath.isNotEmpty && x.realFs != null) {
      final file = File(x.realFs!.resolve(redirectPath));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        '${(pipedLines ?? const []).join('\n')}\n',
        mode: appendMode ? FileMode.append : FileMode.write,
      );
    }
    return !hadError;
  }

  /// Ejecuta un comando individual en el entorno iOS.
  static Future<void> runSingle(
    String name,
    List<String> args,
    CmdExecCtx x, {
    void Function(String, Ln)? outOverride,
  }) async {
    final emit = outOverride ?? x.out;
    switch (name) {
      case 'uname':
        emit(
          args.contains('-a')
              ? 'Darwin NanoAI-iOS ${Platform.operatingSystemVersion} arm64'
              : 'Darwin',
          Ln.stdout,
        );
        return;
      case 'whoami':
        emit('mobile', Ln.stdout);
        return;
      case 'date':
        emit(DateTime.now().toLocal().toIso8601String(), Ln.stdout);
        return;
      case 'env':
        emit('OS=iOS\nSHELL=nano-ios-posix\nPWD=${x.bashCwd.value}', Ln.stdout);
        return;
      case 'which':
        final target = args.isEmpty ? '' : args.first;
        emit(
          supports(target, x.realFs)
              ? '/usr/bin/$target (builtin-ios)'
              : '$target: not found',
          supports(target, x.realFs) ? Ln.stdout : Ln.stderr,
        );
        return;
      case 'curl':
        await IosShellHelpers.runCurl(args, emit);
        return;
      default:
        if (x.realFs != null && x.realFs!.supports(name)) {
          await x.realFs!.run(name, args, out: emit);
          if (name == 'cd') x.bashCwd.value = x.realFs!.cwd;
          return;
        }
        emit('$name: comando no soportado en sandbox iOS', Ln.stderr);
    }
  }
}
