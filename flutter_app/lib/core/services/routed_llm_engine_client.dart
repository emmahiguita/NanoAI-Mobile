// QUÉ: router único de llama.cpp/HTTP, LiteRT/JNI, MNN/JNI, Antigravity CLI (agy) y API Cloud
//   para chat, automatización, navegador y terminal.
// CÓMO: evalúa el motor activo por llamada y consulta readiness real.
// POR QUÉ: conserva prompts, historial y permisos sin duplicar transportes (< 199 líneas).

import 'dart:async';
import 'package:http/http.dart' as http;
import 'external_api_inference_adapter.dart';
import 'inference_media_input.dart';
import 'litert_inference_adapter.dart';
import 'llm_engine_client.dart';
import 'mnn_inference_adapter.dart';
part 'routed_native_generation.dart';

class RoutedLlmEngineClient extends LLMEngineClient {
  final LLMEngineClient llama;
  final LiteRtInferenceAdapter liteRt;
  final MnnInferenceAdapter mnn;
  final ExternalApiInferenceAdapter? externalApi;
  final bool Function() useLiteRt;
  final bool Function() useMnn;
  final bool Function()? useExternalApi;

  RoutedLlmEngineClient({
    required this.llama,
    required this.liteRt,
    required this.mnn,
    required this.useLiteRt,
    required this.useMnn,
    this.externalApi,
    this.useExternalApi,
  });

  bool get _usesExternal =>
      externalApi != null && (useExternalApi?.call() ?? false);

  @override
  Duration get streamIdleTimeout =>
      useMnn() ? const Duration(seconds: 180) : super.streamIdleTimeout;

  @override
  bool get hasActiveStreamRequest =>
      (_usesExternal && externalApi!.hasActiveRequest) ||
      liteRt.hasActiveRequest ||
      mnn.hasActiveRequest ||
      llama.hasActiveStreamRequest;

  @override
  Future<bool> isOnline({
    int attempts = 5,
    Duration requestTimeout = const Duration(seconds: 5),
  }) {
    if (_usesExternal) return externalApi!.isReady();
    if (useLiteRt()) return liteRt.isReady();
    if (useMnn()) return mnn.isReady();
    return llama.isOnline(attempts: attempts, requestTimeout: requestTimeout);
  }

  @override
  Future<bool> hasModel() {
    if (_usesExternal) return externalApi!.isReady();
    if (useLiteRt()) return liteRt.isReady();
    if (useMnn()) return mnn.isReady();
    return llama.hasModel();
  }

  @override
  Future<RuntimeStatus> getStatus() {
    if (_usesExternal) {
      return Future.error(LLMEngineException('Motor externo/CLI activo'));
    }
    if (useLiteRt()) {
      return Future.error(LLMEngineException('LiteRT no expone status HTTP'));
    }
    if (useMnn()) {
      return Future.error(LLMEngineException('MNN no expone status HTTP'));
    }
    return llama.getStatus();
  }

  @override
  Future<bool> cancelRequest(String requestId) {
    if (externalApi != null && externalApi!.ownsRequest(requestId)) {
      return externalApi!.cancel(requestId);
    }
    if (liteRt.ownsRequest(requestId)) return liteRt.cancel(requestId);
    if (mnn.ownsRequest(requestId)) return mnn.cancel(requestId);
    return llama.cancelRequest(requestId);
  }

  @override
  Future<LLMResult> generate({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 256,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    Duration? requestTimeout,
    List<InferenceMediaInput> mediaInputs = const [],
    String? requestId,
    int? queuedAtMs,
  }) async {
    if (_usesExternal) {
      return externalApi!.generate(
        prompt: prompt, temperature: temperature, maxTokens: maxTokens,
        context: context, history: history, requestId: requestId,
        requestTimeout: requestTimeout,
      );
    }
    if (useLiteRt()) {
      return _generateLiteRt(
        requestId: requestId, prompt: prompt, temperature: temperature,
        maxTokens: maxTokens, sessionId: sessionId, context: context,
        history: history, requestTimeout: requestTimeout,
      );
    }
    if (useMnn()) {
      return _generateMnn(
        sessionId: sessionId, requestId: requestId, prompt: prompt,
        temperature: temperature, maxTokens: maxTokens, context: context,
        history: history, requestTimeout: requestTimeout, mediaInputs: mediaInputs,
      );
    }
    return llama.generate(
      prompt: prompt, temperature: temperature, maxTokens: maxTokens,
      sessionId: sessionId, context: context, history: history,
      requestTimeout: requestTimeout, requestId: requestId,
      queuedAtMs: queuedAtMs, mediaInputs: mediaInputs,
    );
  }

  @override
  ({Stream<LLMStreamToken> stream, http.Client client, String requestId})
  generateStream({
    required String prompt,
    double temperature = 0.7,
    double topP = 0.9,
    int maxTokens = 256,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
    List<InferenceMediaInput> mediaInputs = const [],
  }) {
    if (_usesExternal) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: externalApi!.generateTokens(
          prompt: prompt, temperature: temperature, maxTokens: maxTokens,
          context: context, history: history, requestId: id,
        ),
        client: _NativeCancellationLease(() => externalApi!.cancel(id)),
        requestId: id,
      );
    }
    if (useLiteRt()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: liteRt.generateTokens(
          prompt: prompt, temperature: temperature, topP: topP,
          maxTokens: maxTokens, sessionId: sessionId, context: context,
          history: history, requestId: id,
        ),
        client: _NativeCancellationLease(() => liteRt.cancel(id)),
        requestId: id,
      );
    }
    if (useMnn()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: mnn.generateTokens(
          sessionId: sessionId, prompt: prompt, temperature: temperature,
          topP: topP, maxTokens: maxTokens, context: context,
          history: history, mediaInputs: mediaInputs, requestId: id,
        ),
        client: _NativeCancellationLease(() => mnn.cancel(id)),
        requestId: id,
      );
    }
    return llama.generateStream(
      prompt: prompt, temperature: temperature, topP: topP,
      maxTokens: maxTokens, sessionId: sessionId, context: context,
      history: history, requestId: requestId, mediaInputs: mediaInputs,
    );
  }

  @override
  void dispose() {
    llama.dispose();
    super.dispose();
  }
}
