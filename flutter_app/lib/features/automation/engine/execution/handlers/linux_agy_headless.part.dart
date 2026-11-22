part of 'linux_tool_handler.dart';

/// Invoca el binario ARM64 `agy` en modo headless (`-p --output-format json`) sobre `:nanoshell`.
Future<String> _executeAgyHeadless(
  ToolCall call,
  LinuxToolAdapter adapter,
) async {
  final prompt =
      (call.textArg ??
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
  final failure = LinuxToolHandler._failure(res, call.tool);
  if (failure != null) return failure;
  final rawOut = res.stdout.trim();
  if (rawOut.isEmpty) {
    final errOut = res.stderr.trim();
    return '[linux] ${errOut.isNotEmpty ? LinuxToolHandler._bounded(errOut) : 'Antigravity CLI terminó sin respuesta.'}';
  }
  try {
    final decoded = jsonDecode(rawOut);
    if (decoded is Map<String, dynamic>) {
      final status = decoded['status'];
      if (status is String && status.toUpperCase() != 'SUCCESS') {
        final detail = decoded['error']?.toString() ?? status;
        return '[linux] Antigravity CLI: ${LinuxToolHandler._bounded(detail)}';
      }
      final content =
          (decoded['result'] ??
                  decoded['response'] ??
                  decoded['text'] ??
                  rawOut)
              .toString()
              .trim();
      return '### [Antigravity CLI (agy Headless)]\n\n${LinuxToolHandler._bounded(content)}';
    }
  } catch (_) {}
  return '### [Antigravity CLI (agy Headless)]\n\n${LinuxToolHandler._bounded(rawOut)}';
}
