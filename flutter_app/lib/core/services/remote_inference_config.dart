/// Configuración unificada de motor de inferencia: Local, Antigravity CLI (agy),
/// API Cloud (OpenAI/Gemini/DeepSeek) o Servidor PC (nanortime).
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'nano_keystore_storage.dart';

enum InferenceExecutionTarget {
  onDevice,
  antigravityCli,
  cloudApi,
  remotePc;

  static InferenceExecutionTarget fromName(String? raw) {
    for (final v in InferenceExecutionTarget.values) {
      if (v.name == raw) return v;
    }
    return InferenceExecutionTarget.onDevice;
  }
}

class RemoteInferenceConfig {
  final InferenceExecutionTarget target;
  final String serverUrl;
  final String apiKey;
  final String apiModel;

  const RemoteInferenceConfig({
    this.target = InferenceExecutionTarget.onDevice,
    this.serverUrl = 'https://api.openai.com/v1',
    this.apiKey = '',
    this.apiModel = 'gpt-4o-mini',
  });

  bool get isRemote => target != InferenceExecutionTarget.onDevice;
  bool get usesAntigravityCli =>
      target == InferenceExecutionTarget.antigravityCli;
  bool get usesCloudApi => target == InferenceExecutionTarget.cloudApi;
  bool get usesRemotePc => target == InferenceExecutionTarget.remotePc;
  bool get usesExternalAdapter => usesAntigravityCli || usesCloudApi;

  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  String get targetLabel => switch (target) {
        InferenceExecutionTarget.onDevice =>
          _isDesktop ? 'Local (PC)' : 'Local (Móvil)',
        InferenceExecutionTarget.antigravityCli => 'Antigravity CLI (agy)',
        InferenceExecutionTarget.cloudApi =>
          'API Cloud (${apiModel.isEmpty ? "OpenAI" : apiModel})',
        InferenceExecutionTarget.remotePc => 'Servidor PC',
      };

  String get virtualModelPath => switch (target) {
        InferenceExecutionTarget.onDevice => '',
        InferenceExecutionTarget.antigravityCli => 'agy://antigravity-cli',
        InferenceExecutionTarget.cloudApi =>
          'api://${apiModel.trim().isEmpty ? "cloud" : apiModel.trim()}',
        InferenceExecutionTarget.remotePc => 'pc://${serverUrl.trim()}',
      };
}

abstract final class RemoteInferenceSettingsStore {
  static const _targetKey = 'nano_inference_target_v1';
  static const _urlKey = 'nano_inference_server_url_v1';
  static const _modelKey = 'nano_inference_api_model_v1';
  static const _apiKeySecret = 'nano_inference_api_key_v1';
  static const _secureStorage = NanoKeystoreStorage.instance;

  static Future<RemoteInferenceConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final target = InferenceExecutionTarget.fromName(
      prefs.getString(_targetKey),
    );
    final url = prefs.getString(_urlKey) ??
        (target == InferenceExecutionTarget.remotePc
            ? 'http://127.0.0.1:8080'
            : 'https://api.openai.com/v1');
    final apiModel = prefs.getString(_modelKey) ?? 'gpt-4o-mini';
    String apiKey = '';
    try {
      apiKey = await _secureStorage.read(key: _apiKeySecret) ?? '';
    } catch (_) {}

    return RemoteInferenceConfig(
      target: target,
      serverUrl: url,
      apiKey: apiKey,
      apiModel: apiModel,
    );
  }

  static Future<void> save({
    required InferenceExecutionTarget target,
    required String serverUrl,
    required String apiKey,
    required String apiModel,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_targetKey, target.name);
    await prefs.setString(_urlKey, serverUrl.trim());
    await prefs.setString(_modelKey, apiModel.trim());
    try {
      await _secureStorage.write(key: _apiKeySecret, value: apiKey.trim());
    } catch (_) {}
  }
}

class RemoteInferenceNotifier extends StateNotifier<RemoteInferenceConfig> {
  RemoteInferenceNotifier() : super(const RemoteInferenceConfig()) {
    _init();
  }

  Future<void> _init() async {
    state = await RemoteInferenceSettingsStore.load();
  }

  Future<void> updateConfig({
    required InferenceExecutionTarget target,
    required String serverUrl,
    required String apiKey,
    String? apiModel,
  }) async {
    final resolvedModel = (apiModel ?? state.apiModel).trim().isEmpty
        ? 'gpt-4o-mini'
        : (apiModel ?? state.apiModel).trim();
    await RemoteInferenceSettingsStore.save(
      target: target,
      serverUrl: serverUrl,
      apiKey: apiKey,
      apiModel: resolvedModel,
    );
    state = RemoteInferenceConfig(
      target: target,
      serverUrl: serverUrl.trim(),
      apiKey: apiKey.trim(),
      apiModel: resolvedModel,
    );
  }
}

final remoteInferenceConfigProvider =
    StateNotifierProvider<RemoteInferenceNotifier, RemoteInferenceConfig>(
      (ref) => RemoteInferenceNotifier(),
    );
