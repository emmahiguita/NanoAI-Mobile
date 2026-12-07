// external_api_inference_adapter.dart — Adaptador para Antigravity CLI, Ollama local
// y APIs compatibles con OpenAI (/v1/chat/completions).
// QUÉ HACE: Permite que Chat, Automatización, WhatsApp y Terminal usen `agy` o una API
//   externa como motor principal de razonamiento sin cargar un modelo local en RAM.
// POR QUÉ: Desacopla el protocolo OpenAI/CLI del cliente HTTP nativo de llama.cpp (< 199 líneas).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../features/terminal/terminal_types.dart';
import 'api_provider_vision_payload.dart';
import 'inference_media_input.dart';
import 'llm_engine_client.dart';
import 'remote_inference_config.dart';
import 'rootfs_manager.dart';
import 'shell_executor.dart';

part 'external_api_agy_parser.part.dart';
part 'external_api_stream.part.dart';
part 'external_api_cloud_generation.part.dart';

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

  /// Acepta endpoints locales sin llave y exige credencial para servicios cloud.
  Future<bool> isReady() async {
    if (_config.usesAntigravityCli) {
      final executable = File('$_usrDir/bin/agy');
      if (!executable.existsSync() || _isNanoBridgeClient(executable)) {
        return false;
      }
      if (!_shell.initialized) await _shell.init();
      final res = await _shell.execRootfs('$_usrDir/bin/agy', const [
        '--version',
      ], timeout: const Duration(seconds: 4));
      return res.exitCode == 0;
    }
    if (_config.usesCloudApi) {
      final endpoint = Uri.tryParse(_config.serverUrl.trim());
      final local =
          endpoint != null &&
          (endpoint.host == 'localhost' ||
              endpoint.host == '127.0.0.1' ||
              endpoint.host == '::1');
      return endpoint != null &&
          endpoint.hasScheme &&
          endpoint.host.isNotEmpty &&
          (local || _config.apiKey.trim().isNotEmpty);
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

  /// Conserva streaming incremental para Ollama, CLI y backends compatibles con OpenAI.
  Stream<LLMStreamToken> generateTokens({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 512,
    String? context,
    List<Map<String, String>>? history,
    List<InferenceMediaInput> mediaInputs = const [],
    String? requestId,
  }) => externalApiStreamTokens(
    this,
    prompt: prompt,
    temperature: temperature,
    maxTokens: maxTokens,
    context: context,
    history: history,
    mediaInputs: mediaInputs,
    requestId: requestId,
  );
}
