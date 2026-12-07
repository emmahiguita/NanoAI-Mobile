// linux_tool_handler.dart — Manejador gobernado del subsistema Linux y CLI Antigravity (agy).
// QUÉ HACE: Ejecuta operaciones estructuradas de archivo, comandos Linux y el agente autónomo
//   Antigravity CLI (linux.agy) en modo headless JSON sobre el proceso aislado :nanoshell.
// CÓMO: conserva argumentos estructurados y delega la sintaxis de shell al backend.
// POR QUÉ: chat, bots y planes ejecutan comandos gobernados sin una sesión interactiva.
library;

import 'dart:convert';
import '../../../../../core/services/linux_command_line.dart';
import '../../../../../core/services/terminal_dependencies.dart';
import '../../platform/linux_tool_adapter.dart';
import '../platform_verification.dart';
import '../tool_call.dart';
import '../tool_registry.dart';

part 'linux_agy_headless.part.dart';

/// Manejador del subsistema Linux (C9) y puente headless hacia Antigravity CLI (`agy`).
class LinuxToolHandler {
  final LinuxToolAdapter? _adapter;
  final PlatformStateReader? _platformStateReader;

  const LinuxToolHandler({
    LinuxToolAdapter? adapter,
    PlatformStateReader? platformStateReader,
  }) : _adapter = adapter,
       _platformStateReader = platformStateReader;

  /// Ejecuta un tool del subsistema Linux o `linux.agy` con resultado estructurado.
  Future<String> executeLinuxTool(ToolCall call, ToolRegistry registry) async {
    final adapter = _adapter;
    if (adapter == null) {
      return '[linuxOff] Subsistema Linux no disponible: sin distribución '
          'registrada o sin adaptador configurado.';
    }
    final toolLower = call.tool.toLowerCase().trim();
    if (toolLower == 'linux.agy' ||
        toolLower == 'agy' ||
        toolLower == 'agy.run') {
      return _executeAgyHeadless(call, adapter);
    }

    final pathArg = (call.args?['path'] as String?)?.trim();
    final commandArg = (call.args?['command'] as String?)?.trim();
    final arg = (pathArg != null && pathArg.isNotEmpty)
        ? pathArg
        : (commandArg != null && commandArg.isNotEmpty)
        ? commandArg
        : (call.textArg ?? call.selectorArg ?? '').trim();
    if (arg.isEmpty) {
      return '[tool] ${call.tool} requiere "path", "command", "text" o "selector" con el argumento.';
    }

    final def = registry.lookup(call.tool);
    final rawTimeout = int.tryParse('${call.args?['timeout']}');
    final Duration? timeout;
    if ((toolLower == 'linux.run' || toolLower == 'linux.exec') &&
        rawTimeout != null &&
        rawTimeout > 0) {
      timeout = Duration(seconds: rawTimeout.clamp(1, 600));
    } else {
      timeout = def?.timeout;
    }
    final rawCwd = (call.args?['cwd'] as String?)?.trim();
    final cwd = (rawCwd != null && rawCwd.isNotEmpty) ? rawCwd : null;
    final envRaw = call.args?['environment'];
    final environment = envRaw is Map<String, dynamic>
        ? envRaw.map((k, v) => MapEntry(k, '$v'))
        : null;
    final LinuxCommandResult result;
    switch (toolLower) {
      case 'linux.list':
        result = await adapter.list(
          arg,
          cwd: cwd,
          environment: environment,
          timeout: timeout,
        );
      case 'linux.readfile' || 'linux.file.read':
        result = await adapter.readFile(
          arg,
          cwd: cwd,
          environment: environment,
          timeout: timeout,
        );
      case 'linux.writefile' || 'linux.file.write':
        final content = (call.args?['content'] as String?) ?? call.text ?? '';
        result = await adapter.writeFile(
          arg,
          content,
          cwd: cwd,
          environment: environment,
          timeout: timeout,
        );
      default:
        if ((call.args?['distro'] as String?)?.toLowerCase() == 'alpine') {
          return _executeInAlpine(arg, timeout: timeout);
        }
        final extraArgs = call.args?['arguments'] ?? call.args?['args'];
        try {
          if (extraArgs != null && extraArgs is! List) {
            return '[linux] arguments debe ser una lista.';
          }
          if (extraArgs is List) {
            result = await adapter.runStructured(
              arg,
              extraArgs.map((value) => '$value').toList(),
              cwd: cwd,
              environment: environment,
              timeout: timeout,
            );
          } else if (LinuxCommandLine.requiresShell(arg)) {
            result = await adapter.runCommand(
              arg,
              cwd: cwd,
              environment: environment,
              timeout: timeout,
            );
          } else {
            final words = LinuxCommandLine.words(arg);
            if (words.isEmpty || words.first.isEmpty) {
              return '[linux] Falta el ejecutable.';
            }
            result = await adapter.runStructured(
              words.first,
              words.sublist(1),
              cwd: cwd,
              environment: environment,
              timeout: timeout,
            );
          }
        } on FormatException catch (error) {
          return '[linux] ${error.message}';
        }
    }
    final failure = _failure(result, call.tool);
    if (failure != null) return failure;
    if ((call.tool == 'linux.writeFile' || toolLower == 'linux.file.write') &&
        _platformStateReader != null) {
      final r = await _platformStateReader.evaluate(FileExists(arg));
      if (r is PlatformPredicateSatisfied) {
        return 'Archivo escrito y verificado en "$arg".';
      }
    }
    final out = result.stdout.trim();
    final stderr = result.stderr.trim();
    return 'Linux ${call.tool} →\n${out.isEmpty ? '(sin salida)' : _bounded(out)}'
        '${stderr.isEmpty ? '' : '\nstderr: ${_bounded(stderr)}'}';
  }

  /// Conserva el estado real del worker incluso si el CLI escribió en stdout.
  static String? _failure(LinuxCommandResult result, String tool) {
    if (result.ok && result.exitCode == 0) return null;
    final error = (result.infrastructureError ?? result.stderr).trim();
    final detail = error.isEmpty ? result.stdout.trim() : error;
    if (error.contains('cancellation unconfirmed') ||
        result.exitCode == null && result.ok) {
      return '[timeoutOutcomeUnknown] $tool: resultado incierto. ${_bounded(detail)}';
    }
    return '[linux] $tool · código ${result.exitCode ?? 'sin salida'}'
        '${detail.isEmpty ? '' : ': ${_bounded(detail)}'}';
  }

  /// Ejecuta un comando dentro de Alpine ARM64 (PRoot sin root), instalando ~3.8 MB si falta.
  Future<String> _executeInAlpine(String cmd, {Duration? timeout}) async {
    final deps = TerminalDependencies.instance;
    if (deps.alpine == null || deps.proot == null) await deps.initAll();
    final alpine = deps.alpine, proot = deps.proot;
    if (alpine == null || proot == null) return '[alpine] Subsistema PRoot/Alpine no disponible.';
    if (!await alpine.isInstalled()) {
      await alpine.install(onProgress: (_, _) {});
      if (!await alpine.isInstalled()) return '[alpine] No se pudo instalar Alpine ARM64.';
    }
    final session = await alpine.start();
    final out = StringBuffer(), err = StringBuffer();
    final code = await proot.exec(
      rootfs: session.rootfsPath,
      command: '/bin/sh',
      args: ['-c', cmd],
      onOut: out.writeln,
      onErr: err.writeln,
      timeout: timeout ?? const Duration(seconds: 120),
    );
    final stdoutText = out.toString().trim(), stderrText = err.toString().trim();
    if (code != 0) {
      return '[alpine] código $code${stderrText.isEmpty ? '' : ': ${_bounded(stderrText)}'}';
    }
    return 'Alpine →\n${stdoutText.isEmpty ? '(sin salida)' : _bounded(stdoutText)}'
        '${stderrText.isEmpty ? '' : '\nstderr: ${_bounded(stderrText)}'}';
  }

  /// Limita la salida que entra al turno del agente y señala el recorte.
  static String _bounded(String value) => value.length > 2400
      ? '${value.substring(0, 2400)}… (salida recortada)'
      : value;
}
