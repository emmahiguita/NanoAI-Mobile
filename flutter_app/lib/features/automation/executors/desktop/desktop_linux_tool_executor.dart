import 'dart:convert';

import '../../../../../core/host/host_process.dart';
import '../../../../../core/projects/project_registry.dart';
import '../../engine/execution/tool_call.dart';
import '../../engine/execution/tool_registry.dart';
import '../linux/linux_automation_types.dart';
import 'desktop_linux_automation_executor.dart';

/// Traduce las tools históricas `linux.*` al ejecutor de escritorio.
///
/// **QUÉ HACE:** Mantiene la sintaxis que el modelo ya conoce, pero usa rutas
/// confinadas y procesos reales del host en vez de `/system/bin/sh`.
/// **CÓMO FUNCIONA:** FS vía [DesktopLinuxAutomationExecutor]; comandos libres
/// vía [HostProcess] con shell nativo y `cwd` en el proyecto activo.
/// **POR QUÉ:** En Windows el backend Android no existe y estas tools fallaban.
class DesktopLinuxToolExecutor {
  DesktopLinuxToolExecutor({HostProcess? process})
    : _process = process ?? const HostProcess(),
      _executor = DesktopLinuxAutomationExecutor();

  final HostProcess _process;
  final DesktopLinuxAutomationExecutor _executor;

  Future<String> execute(ToolCall call, ToolRegistry registry) async {
    final tool = call.tool.toLowerCase().trim();
    final args = call.args ?? const <String, dynamic>{};
    final path = _text(args, ['path', 'file', 'target']) ?? call.selectorArg;
    switch (tool) {
      case 'linux.list':
        if (path == null || path.trim().isEmpty) {
          return '[tool] linux.list requiere "path".';
        }
        final res = await _executor.listFiles(path, recursive: args['recursive'] == true);
        return _format(res, 'list "$path"');

      case 'linux.readfile' || 'linux.file.read':
        if (path == null || path.trim().isEmpty) {
          return '[tool] linux.readFile requiere "path".';
        }
        final maxBytes = (args['maxBytes'] as num?)?.toInt();
        final res = await _executor.readFile(path, maxBytes: maxBytes);
        return _format(res, 'read "$path"');

      case 'linux.writefile' || 'linux.file.write':
        if (path == null || path.trim().isEmpty) {
          return '[tool] linux.writeFile requiere "path".';
        }
        final content = args['content'] ?? args['text'] ?? call.text ?? '';
        if (content is! String) {
          return '[tool] linux.writeFile requiere "content" de texto.';
        }
        final res = await _executor.writeFile(path, content);
        return _format(res, 'write "$path"');

      case 'linux.run' || 'linux.exec' || 'linux.script.run':
        return _runCommand(call, args);

      case 'linux.agy' || 'agy' || 'agy.run':
        return _runAgy(call, args);

      default:
        return '[tool] Tool Linux no soportada en escritorio: "${call.tool}".';
    }
  }

  Future<String> _runCommand(ToolCall call, Map<String, dynamic> args) async {
    final command = _text(args, ['command', 'cmd', 'executable']) ?? call.text;
    if (command == null || command.trim().isEmpty) {
      return '[tool] linux.run requiere "command".';
    }
    final rawCwd = _text(args, ['cwd', 'workDir']);
    String? cwd;
    try {
      cwd = rawCwd == null
          ? ProjectRegistry.instance.active?.rootPath
          : ProjectRegistry.instance.resolvePath(rawCwd);
    } on Object catch (error) {
      return '[linuxFail] cwd: $error';
    }
    final list = args['arguments'] ?? args['args'];
    if (list is List) {
      final res = await _executor.executeStructured(
        command,
        list.map((value) => '$value').toList(),
        cwd: cwd,
      );
      return _format(res, command);
    }
    final result = await _process.run(command, const [], shell: true, cwd: cwd);
    if (!result.ok) {
      final detail = result.stderr.trim().isEmpty ? result.stdout.trim() : result.stderr.trim();
      return '[linuxFail] ${result.timedOut ? 'timeout' : 'código ${result.exitCode}'}: $detail';
    }
    final out = result.stdout.trim();
    return out.isEmpty ? 'SUCCESS: comando sin salida.' : 'SUCCESS:\n$out';
  }

  Future<String> _runAgy(ToolCall call, Map<String, dynamic> args) async {
    final prompt = _text(args, ['prompt', 'text']) ?? call.text;
    if (prompt == null || prompt.trim().isEmpty) {
      return '[linux.agy] Se requiere "text" o "prompt".';
    }
    final binary = await _process.which('agy');
    if (binary == null) {
      return '[linux.agy] No se encontró el binario real "agy" en PATH. '
          'Instálalo o usa "nano-agy" para el bridge local.';
    }
    final model = _text(args, ['model']);
    final cwd = ProjectRegistry.instance.active?.rootPath;
    final result = await _process.run(
      binary,
      ['-p', prompt, '--output-format', 'json', if (model != null) ...['--model', model]],
      cwd: cwd,
      timeout: const Duration(seconds: 120),
    );
    if (!result.ok) {
      final detail = result.stderr.trim().isEmpty ? result.stdout.trim() : result.stderr.trim();
      return '[linux] agy falló: $detail';
    }
    final raw = result.stdout.trim();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final content = (decoded['result'] ?? decoded['response'] ?? decoded['text'] ?? raw).toString();
        return '### [agy real]\n\n$content';
      }
    } catch (_) {}
    return '### [agy real]\n\n$raw';
  }

  String _format<T>(dynamic res, String label) {
    if (res.ok) {
      final data = res.data;
      if (data is List<LinuxFileEntry>) {
        final names = data.take(12).map((entry) => entry.name).join(', ');
        return 'SUCCESS: $label (${data.length} entradas) $names';
      }
      final out = res.stdout is String ? (res.stdout as String).trim() : '';
      return 'SUCCESS: $label${out.isEmpty ? '' : '\n$out'}';
    }
    if (res.executedOk == true && res.isVerified != true) {
      return '[completedUnverified] $label: ${res.verification.details}';
    }
    final error = res.stderr is String && (res.stderr as String).trim().isNotEmpty
        ? res.stderr as String
        : '${res.verification.details}';
    return '[linuxFail] $label: ${error.trim()}';
  }

  String? _text(Map<String, dynamic> args, List<String> keys) {
    for (final key in keys) {
      final value = args[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }
}
