// linux_tool_handler.dart — Manejador gobernado del subsistema Linux y CLI Antigravity (agy).
// QUÉ HACE: Ejecuta operaciones estructuradas de archivo, comandos Linux y el agente autónomo
//   Antigravity CLI (linux.agy) en modo headless JSON sobre el proceso aislado :nanoshell.
// CÓMO FUNCIONA: Enruta list/readFile/writeFile/run/agy hacia LinuxToolAdapter, sanitiza
//   operadores de shell y parsea la salida estructurada de agy (-p --output-format json).
// POR QUÉ: Cierra AUD-P0-04 permitiendo que Chat, Bots y Skills usen agy sin abrir Terminal (< 199 líneas).
library;

import 'dart:convert';
import '../../platform/linux_tool_adapter.dart';
import '../platform_verification.dart';
import '../tool_call.dart';
import '../tool_registry.dart';

/// Manejador del subsistema Linux (C9) y puente headless hacia Antigravity CLI (`agy`).
class LinuxToolHandler {
  final LinuxToolAdapter? _adapter;
  final PlatformStateReader? _platformStateReader;

  const LinuxToolHandler({
    LinuxToolAdapter? adapter,
    PlatformStateReader? platformStateReader,
  }) : _adapter = adapter,
       _platformStateReader = platformStateReader;

  /// TER-AUT-02: true si [command] contiene operadores que solo bash puede interpretar.
  static bool hasShellOperators(String command) {
    return command.contains('|') ||
        command.contains(';') ||
        command.contains('&&') ||
        command.contains('||') ||
        command.contains(r'$(') ||
        command.contains('`') ||
        command.contains('>') ||
        command.contains('<') ||
        command.contains('\n');
  }

  /// Ejecuta un tool del subsistema Linux o `linux.agy` con resultado estructurado.
  Future<String> executeLinuxTool(ToolCall call, ToolRegistry registry) async {
    final adapter = _adapter;
    if (adapter == null) {
      return '[linuxOff] Subsistema Linux no disponible: sin distribución '
          'registrada o sin adaptador configurado.';
    }
    final toolLower = call.tool.toLowerCase().trim();
    if (toolLower == 'linux.agy' || toolLower == 'agy' || toolLower == 'agy.run') {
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
    final rawTimeout = call.args?['timeout'] is num
        ? (call.args!['timeout'] as num).toInt()
        : int.tryParse('${call.args?['timeout']}');
    final Duration? timeout;
    if ((toolLower == 'linux.run' || toolLower == 'linux.exec') &&
        rawTimeout != null &&
        rawTimeout > 0) {
      final seconds = rawTimeout > 1000 ? (rawTimeout / 1000).round() : rawTimeout;
      timeout = Duration(seconds: seconds.clamp(1, 600));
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
        result = await adapter.list(arg, cwd: cwd, environment: environment, timeout: timeout);
      case 'linux.readfile' || 'linux.file.read':
        result = await adapter.readFile(arg, cwd: cwd, environment: environment, timeout: timeout);
      case 'linux.writefile' || 'linux.file.write':
        final content = (call.args?['content'] as String?) ?? call.text ?? '';
        result = await adapter.writeFile(arg, content, cwd: cwd, environment: environment, timeout: timeout);
      default:
        final extraArgs = call.args?['arguments'] ?? call.args?['args'];
        if (extraArgs is List && extraArgs.isNotEmpty) {
          final typedArgs = extraArgs.map((a) => a.toString()).toList();
          result = await adapter.runStructured(arg, typedArgs, cwd: cwd, environment: environment, timeout: timeout);
        } else if (hasShellOperators(arg)) {
          result = await adapter.runCommand(arg, cwd: cwd, environment: environment, timeout: timeout);
        } else {
          result = await adapter.runStructured(arg, const [], cwd: cwd, environment: environment, timeout: timeout);
        }
    }
    if (!result.ok) {
      final err = (result.infrastructureError ?? result.stderr).trim();
      if (toolLower == 'linux.run' &&
          (err.contains('cancellation unconfirmed') ||
              (result.exitCode == -1 && err.contains('worker timeout')))) {
        return '[timeoutOutcomeUnknown] linux.run excedió el tiempo límite y su cancelación '
            'no pudo confirmarse de inmediato; resultado desconocido: $err';
      }
      return '[linux] ${result.infrastructureError}';
    }
    if (result.exitCode != null && result.exitCode != 0) {
      final err = result.stderr.trim();
      if (toolLower == 'linux.run' &&
          (err.contains('cancellation unconfirmed') ||
              (result.exitCode == -1 && err.contains('worker timeout')))) {
        return '[timeoutOutcomeUnknown] linux.run excedió el tiempo límite y su cancelación '
            'no pudo confirmarse de inmediato; resultado desconocido: $err';
      }
      return '[linux] comando terminó con exitCode=${result.exitCode}${err.isNotEmpty ? ': $err' : ''}';
    }
    if ((call.tool == 'linux.writeFile' || toolLower == 'linux.file.write') &&
        _platformStateReader != null) {
      final r = await _platformStateReader.evaluate(FileExists(arg));
      if (r is PlatformPredicateSatisfied) {
        return 'Archivo escrito y verificado en "$arg".';
      }
    }
    final out = result.stdout.trim();
    final tail = out.length > 800 ? '${out.substring(0, 800)}…' : out;
    return 'Linux ${call.tool} →\n${tail.isEmpty ? '(sin salida)' : tail}';
  }

  /// Invoca el binario ARM64 `agy` en modo headless (`-p --output-format json`) sobre `:nanoshell`.
  Future<String> _executeAgyHeadless(ToolCall call, LinuxToolAdapter adapter) async {
    final prompt = (call.textArg ??
            (call.args?['prompt'] as String?) ??
            (call.args?['command'] as String?) ??
            call.selectorArg ??
            '')
        .trim();
    if (prompt.isEmpty) {
      return '[linux.agy] Se requiere "text" o "prompt" con la instrucción para Antigravity CLI.';
    }
    final model = (call.args?['model'] as String?)?.trim();
    final cwd = (call.args?['cwd'] as String?)?.trim();
    final agyArgs = <String>[
      '-p',
      prompt,
      '--output-format',
      'json',
      if (model != null && model.isNotEmpty) ...['--model', model],
    ];
    final res = await adapter.runStructured(
      'agy',
      agyArgs,
      cwd: (cwd != null && cwd.isNotEmpty) ? cwd : null,
      timeout: const Duration(seconds: 90),
    );
    if (!res.ok) {
      return '[linux.agy:error] ${res.infrastructureError ?? res.stderr}';
    }
    final rawOut = res.stdout.trim();
    if (rawOut.isEmpty) {
      final errOut = res.stderr.trim();
      return errOut.isNotEmpty
          ? '[linux.agy] Exit=${res.exitCode}: $errOut'
          : '[linux.agy] Sin respuesta (verifica sesión con "antigravity login" en Terminal).';
    }
    try {
      final decoded = jsonDecode(rawOut);
      if (decoded is Map<String, dynamic>) {
        final content = (decoded['result'] ?? decoded['response'] ?? decoded['text'] ?? rawOut).toString().trim();
        return '### [Antigravity CLI (agy Headless)]\n\n$content';
      }
    } catch (_) {}
    final bounded = rawOut.length > 2400 ? '${rawOut.substring(0, 2400)}…' : rawOut;
    return '### [Antigravity CLI (agy Headless)]\n\n$bounded';
  }
}
