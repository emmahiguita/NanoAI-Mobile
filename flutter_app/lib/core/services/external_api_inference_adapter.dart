// external_api_inference_adapter.dart — Adaptador de inferencia para Antigravity CLI (agy)
// y APIs Cloud compatibles con OpenAI (/v1/chat/completions).
// QUÉ HACE: Permite que Chat, Automatización, WhatsApp y Terminal usen `agy` o una API
//   externa como motor principal de razonamiento sin cargar un modelo local en RAM.
// POR QUÉ: Desacopla el protocolo OpenAI/CLI del cliente HTTP nativo de llama.cpp (< 199 líneas).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'llm_engine_client.dart';
import 'remote_inference_config.dart';
import 'rootfs_manager.dart';
import 'shell_executor.dart';

class ExternalApiInferenceAdapter {
  RemoteInferenceConfig _config = const RemoteInferenceConfig();
  final Set<String> _activeRequests = <String>{};
  late final ShellExecutor _shell = ShellExecutor(rootfs: RootfsManager.instance);

  RemoteInferenceConfig get config => _config;
  bool get isEnabled => _config.usesExternalAdapter;
  bool get hasActiveRequest => _activeRequests.isNotEmpty;
  bool ownsRequest(String requestId) => _activeRequests.contains(requestId);

  void updateConfig(RemoteInferenceConfig next) => _config = next;

  Future<bool> isReady() async {
    if (_config.usesAntigravityCli) {
      if (File('/data/user/0/dev.nanoai.mobile/files/nano/usr/bin/agy').existsSync()) {
        return true;
      }
      if (!_shell.initialized) await _shell.init();
      final res = await _shell.execRootfs(
        'agy', const ['--version'], timeout: const Duration(seconds: 4),
      );
      return res.exitCode == 0;
    }
    if (_config.usesCloudApi) {
      return _config.serverUrl.trim().isNotEmpty && _config.apiKey.trim().isNotEmpty;
    }
    return false;
  }

  Future<bool> cancel(String requestId) async => _activeRequests.remove(requestId);

  Future<LLMResult> generate({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 512,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
    Duration? requestTimeout,
  }) async {
    final id = requestId ?? LLMEngineClient.newRequestId();
    _activeRequests.add(id);
    try {
      if (_config.usesAntigravityCli) {
        return await _generateViaAgy(
          prompt: prompt, context: context, history: history,
          timeout: requestTimeout ?? const Duration(seconds: 90),
        );
      }
      return await _generateViaCloudApi(
        prompt: prompt, temperature: temperature, maxTokens: maxTokens,
        context: context, history: history,
        timeout: requestTimeout ?? const Duration(seconds: 60),
      );
    } finally {
      _activeRequests.remove(id);
    }
  }

  Stream<LLMStreamToken> generateTokens({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 512,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
  }) async* {
    final res = await generate(
      prompt: prompt, temperature: temperature, maxTokens: maxTokens,
      context: context, history: history, requestId: requestId,
    );
    if (res.text.isNotEmpty) yield LLMStreamToken(content: res.text, stop: false);
    yield LLMStreamToken(content: '', stop: true, tps: res.tps);
  }

  Future<LLMResult> _generateViaAgy({
    required String prompt,
    String? context,
    List<Map<String, String>>? history,
    required Duration timeout,
  }) async {
    if (!_shell.initialized) await _shell.init();
    final fullPrompt = StringBuffer();
    if (context != null && context.trim().isNotEmpty) {
      fullPrompt.writeln('Contexto del sistema:\n${context.trim()}\n');
    }
    if (history != null && history.isNotEmpty) {
      final recent = history.length > 6 ? history.sublist(history.length - 6) : history;
      for (final msg in recent) {
        final content = (msg['content'] ?? '').trim();
        if (content.isNotEmpty) fullPrompt.writeln('[${msg['role'] ?? 'user'}]: $content');
      }
    }
    fullPrompt.write(prompt.trim());
    final sw = Stopwatch()..start();
    final res = await _shell.execRootfs(
      'agy', ['-p', fullPrompt.toString(), '--output-format', 'json'],
      env: const {'HOME': '/data/user/0/dev.nanoai.mobile/files/nano/home'},
      timeout: timeout,
    );
    sw.stop();
    final rawOut = res.stdout.trim();
    if (res.exitCode != 0 && rawOut.isEmpty) {
      throw LLMEngineException(
        res.stderr.trim().isNotEmpty
            ? res.stderr.trim()
            : 'Antigravity CLI (agy) finalizó con código ${res.exitCode}',
      );
    }
    String clean = rawOut;
    try {
      final decoded = jsonDecode(rawOut);
      if (decoded is Map) {
        clean = (decoded['response'] ?? decoded['result'] ?? decoded['output'] ??
                decoded['text'] ?? decoded['content'] ?? rawOut).toString().trim();
      }
    } catch (_) {}
    final secs = (sw.elapsedMilliseconds / 1000.0).clamp(0.1, 3600.0);
    return LLMResult(text: clean, tps: (clean.length / 4.0).clamp(1.0, 32000.0) / secs);
  }

  Future<LLMResult> _generateViaCloudApi({
    required String prompt,
    required double temperature,
    required int maxTokens,
    String? context,
    List<Map<String, String>>? history,
    required Duration timeout,
  }) async {
    final base = _config.serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final endpoint = base.endsWith('/chat/completions')
        ? base
        : (base.endsWith('/v1') ? '$base/chat/completions' : '$base/v1/chat/completions');
    final messages = <Map<String, String>>[
      if (context != null && context.trim().isNotEmpty)
        {'role': 'system', 'content': context.trim()},
      if (history != null)
        for (final m in history)
          if ((m['content'] ?? '').trim().isNotEmpty)
            {'role': m['role'] ?? 'user', 'content': m['content']!.trim()},
      {'role': 'user', 'content': prompt},
    ];
    final sw = Stopwatch()..start();
    final resp = await http.post(
      Uri.parse(endpoint),
      headers: {
        'Content-Type': 'application/json',
        if (_config.apiKey.trim().isNotEmpty) 'Authorization': 'Bearer ${_config.apiKey.trim()}',
      },
      body: jsonEncode({
        'model': _config.apiModel.trim().isEmpty ? 'gpt-4o-mini' : _config.apiModel.trim(),
        'messages': messages,
        'temperature': temperature,
        'max_tokens': maxTokens,
      }),
    ).timeout(timeout);
    sw.stop();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw LLMEngineException('API HTTP ${resp.statusCode}: ${resp.body}');
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List?;
    final first = choices != null && choices.isNotEmpty ? choices.first as Map<String, dynamic> : null;
    final msg = first?['message'] as Map<String, dynamic>?;
    final text = (msg?['content'] ?? first?['text'] ?? '').toString().trim();
    final secs = (sw.elapsedMilliseconds / 1000.0).clamp(0.1, 3600.0);
    return LLMResult(text: text, tps: (text.length / 4.0) / secs);
  }
}
