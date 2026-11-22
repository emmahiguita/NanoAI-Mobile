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
import '../../features/terminal/agy_agent_logic.dart';
import '../../features/terminal/terminal_types.dart';
import 'api_provider_vision_payload.dart';
import 'inference_media_input.dart';
import 'llm_engine_client.dart';
import 'remote_inference_config.dart';
import 'rootfs_manager.dart';
import 'shell_executor.dart';

part 'external_api_agy_parser.part.dart';

class ExternalApiInferenceAdapter {
  RemoteInferenceConfig _config = const RemoteInferenceConfig();
  final Set<String> _activeRequests = <String>{};
  final Map<String, http.Client> _httpClients = <String, http.Client>{};
  late final ShellExecutor _shell = ShellExecutor(
    rootfs: RootfsManager.instance,
  );

  RemoteInferenceConfig get config => _config;
  bool get isEnabled => _config.usesExternalAdapter;
  bool get hasActiveRequest => _activeRequests.isNotEmpty;
  bool ownsRequest(String requestId) => _activeRequests.contains(requestId);

  void updateConfig(RemoteInferenceConfig next) => _config = next;

  String get _usrDir =>
      RootfsManager.instance.usrDir ??
      '/data/user/0/dev.nanoai.mobile/files/nano/usr';

  String get _homeDir => '${Directory(_usrDir).parent.path}/home';

  static bool isNanoBridgeScriptSource(String source) =>
      source.contains('B_PORT="7788"') &&
      (source.contains('Nano Antigravity CLI') ||
          source.contains('127.0.0.1:7788'));

  Future<bool> isReady() async {
    if (_config.usesAntigravityCli) {
      final executable = File('$_usrDir/bin/agy');
      if (!executable.existsSync() || _isNanoBridgeClient(executable)) {
        return true;
      }
      if (!_shell.initialized) await _shell.init();
      final res = await _shell.execRootfs(
        '$_usrDir/bin/agy',
        const ['--version'],
        timeout: const Duration(seconds: 4),
      );
      return res.exitCode == 0;
    }
    if (_config.usesCloudApi) {
      return _config.serverUrl.trim().isNotEmpty &&
          _config.apiKey.trim().isNotEmpty;
    }
    return false;
  }

  Future<bool> cancel(String requestId) async {
    _httpClients.remove(requestId)?.close();
    return _activeRequests.remove(requestId);
  }

  Future<LLMResult> generate({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 512,
    String? context,
    List<Map<String, String>>? history,
    List<InferenceMediaInput> mediaInputs = const [],
    String? requestId,
    Duration? requestTimeout,
  }) async {
    final id = requestId ?? LLMEngineClient.newRequestId();
    _activeRequests.add(id);
    try {
      if (_config.usesAntigravityCli) {
        final res = await _generateViaAgy(
          prompt: prompt,
          context: context,
          history: history,
          timeout: requestTimeout ?? const Duration(seconds: 90),
        );
        if (!_activeRequests.contains(id)) {
          throw LLMEngineException('Generación cancelada.');
        }
        return res;
      }
      return await _generateViaCloudApi(
        requestId: id,
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        context: context,
        history: history,
        mediaInputs: mediaInputs,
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
    List<InferenceMediaInput> mediaInputs = const [],
    String? requestId,
  }) async* {
    final id = requestId ?? LLMEngineClient.newRequestId();
    final res = await generate(
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
      context: context,
      history: history,
      mediaInputs: mediaInputs,
      requestId: id,
    );
    if (res.text.isNotEmpty) {
      for (final m in RegExp(r'\S+\s*').allMatches(res.text)) {
        yield LLMStreamToken(content: m.group(0)!, stop: false);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    yield LLMStreamToken(content: '', stop: true, tps: res.tps);
  }

  Future<LLMResult> _generateViaCloudApi({
    required String requestId,
    required String prompt,
    required double temperature,
    required int maxTokens,
    String? context,
    List<Map<String, String>>? history,
    List<InferenceMediaInput> mediaInputs = const [],
    required Duration timeout,
  }) async {
    final base = _config.serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final endpoint = base.endsWith('/chat/completions')
        ? base
        : (base.endsWith('/v1') ? '$base/chat/completions' : '$base/v1/chat/completions');
    final messages = await _buildCloudMessages(
      prompt: prompt,
      context: context,
      history: history,
      mediaInputs: mediaInputs,
    );
    final client = _httpClients[requestId] = http.Client();
    final sw = Stopwatch()..start();
    try {
      final model = _config.apiModel.trim().isEmpty ? 'gpt-4o-mini' : _config.apiModel.trim();
      final resp = await client.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          if (_config.apiKey.trim().isNotEmpty)
            'Authorization': 'Bearer ${_config.apiKey.trim()}',
        },
        body: jsonEncode({
          'model': model,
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
      final first = (choices != null && choices.isNotEmpty)
          ? choices.first as Map<String, dynamic>
          : null;
      final msg = first?['message'] as Map<String, dynamic>?;
      final text = (msg?['content'] ?? first?['text'] ?? '').toString().trim();
      final secs = (sw.elapsedMilliseconds / 1000.0).clamp(0.1, 3600.0);
      return LLMResult(text: text, tps: (text.length / 4.0) / secs);
    } finally {
      _httpClients.remove(requestId)?.close();
    }
  }
}
