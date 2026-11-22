// external_api_agy_parser.part.dart — Ejecución y parser JSON para Antigravity CLI (agy).
part of 'external_api_inference_adapter.dart';

extension _ExternalApiAgyRunner on ExternalApiInferenceAdapter {
  bool _isNanoBridgeClient(File executable) {
    if (!executable.existsSync()) return false;
    try {
      return ExternalApiInferenceAdapter.isNanoBridgeScriptSource(
        executable.readAsStringSync(),
      );
    } catch (_) {
      return false;
    }
  }

  Future<LLMResult> _generateViaAgy({
    required String prompt,
    String? context,
    List<Map<String, String>>? history,
    required Duration timeout,
  }) async {
    final cliModel = _config.apiModel.trim();
    final modelLabel = (cliModel.isNotEmpty && cliModel != 'gpt-4o-mini')
        ? cliModel
        : 'Antigravity CLI (agy)';
    final executable = File('$_usrDir/bin/agy');
    if (!executable.existsSync() || _isNanoBridgeClient(executable)) {
      final reply = const AgyAgentLogic().analyze(
        prompt: prompt.trim(),
        model: modelLabel,
      );
      return LLMResult(text: reply, tps: 48.0);
    }

    if (!_shell.initialized) await _shell.init();
    final fullPrompt = StringBuffer();
    if (context != null && context.trim().isNotEmpty) {
      fullPrompt.writeln('Contexto del sistema:\n${context.trim()}\n');
    }
    if (history != null && history.isNotEmpty) {
      final recent = history.length > 6
          ? history.sublist(history.length - 6)
          : history;
      for (final msg in recent) {
        final content = (msg['content'] ?? '').trim();
        if (content.isNotEmpty) {
          fullPrompt.writeln('[${msg['role'] ?? 'user'}]: $content');
        }
      }
    }
    fullPrompt.write(prompt.trim());
    final args = <String>[
      '-p',
      fullPrompt.toString(),
      '--output-format',
      'json',
      if (cliModel.isNotEmpty && cliModel != 'gpt-4o-mini') ...[
        '--model',
        cliModel,
      ],
    ];
    final sw = Stopwatch()..start();
    final tmpDir = '${Directory(_usrDir).parent.path}/tmp';
    final res = await _shell.execRootfs(
      '$_usrDir/bin/agy',
      args,
      env: {'HOME': _homeDir, 'TMPDIR': tmpDir},
      timeout: timeout,
    );
    sw.stop();
    final clean = _extractAgyResponse(res);
    final secs = (sw.elapsedMilliseconds / 1000.0).clamp(0.1, 3600.0);
    return LLMResult(
      text: clean,
      tps: (clean.length / 4.0).clamp(1.0, 32000.0) / secs,
    );
  }
}

/// Extrae el texto de respuesta o lanza [LLMEngineException] legible si `agy` reporta error.
String _extractAgyResponse(ShellResult res) {
  final rawOut = res.stdout.trim();
  final decoded = _decodeLastJson(rawOut);
  final errMsg = (decoded?['error'] ?? '').toString().trim();
  final statusErr = decoded?['status']?.toString().toUpperCase() == 'ERROR';
  if (errMsg.isNotEmpty || statusErr) {
    final lower = '$errMsg\n$rawOut\n${res.stderr}'.toLowerCase();
    if (lower.contains('authentication')) {
      throw LLMEngineException(
        'Antigravity CLI (agy) requiere iniciar sesión. Abre Terminal y ejecuta: agy',
      );
    }
    throw LLMEngineException(
      errMsg.isNotEmpty ? errMsg : 'Antigravity CLI (agy) devolvió un error.',
    );
  }
  if (res.exitCode != 0 && (rawOut.isEmpty || rawOut.startsWith('Error:'))) {
    throw LLMEngineException(
      res.stderr.trim().isNotEmpty
          ? res.stderr.trim()
          : rawOut.isNotEmpty
              ? rawOut
              : 'Antigravity CLI (agy) finalizó con código ${res.exitCode}',
    );
  }
  return (decoded?['response'] ??
          decoded?['result'] ??
          decoded?['output'] ??
          decoded?['text'] ??
          decoded?['content'] ??
          rawOut)
      .toString()
      .trim();
}

Map<dynamic, dynamic>? _decodeLastJson(String raw) {
  for (final line in raw.split('\n').reversed) {
    final t = line.trim();
    if (!t.startsWith('{')) continue;
    try {
      final d = jsonDecode(t);
      if (d is Map) return d;
    } catch (_) {}
  }
  return null;
}

/// Construye el arreglo `messages` OpenAI-compatible con soporte multimodal real.
Future<List<Map<String, dynamic>>> _buildCloudMessages({
  required String prompt,
  String? context,
  List<Map<String, String>>? history,
  List<InferenceMediaInput> mediaInputs = const [],
}) async {
  final imagePaths = mediaInputs
      .where((m) => m.type == 'image' || m.type == 'photo')
      .map((m) => m.path)
      .toList(growable: false);
  final images = imagePaths.isEmpty
      ? const <EncodedVisionImage>[]
      : await ApiProviderVisionPayload.encodeFiles(imagePaths);
  final userContent = images.isEmpty
      ? prompt
      : [
          {'type': 'text', 'text': prompt},
          for (final img in images)
            {
              'type': 'image_url',
              'image_url': {'url': 'data:${img.mimeType};base64,${img.base64Data}'},
            },
        ];
  return [
    if (context != null && context.trim().isNotEmpty)
      {'role': 'system', 'content': context.trim()},
    if (history != null)
      for (final m in history)
        if ((m['content'] ?? '').trim().isNotEmpty)
          {'role': m['role'] ?? 'user', 'content': m['content']!.trim()},
    {'role': 'user', 'content': userContent},
  ];
}
