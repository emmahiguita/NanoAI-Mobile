// QUÉ: router único de llama.cpp/HTTP, LiteRT/JNI, MNN/JNI, Antigravity CLI (agy) y API Cloud
//   para chat, automatización, navegador y terminal.
// CÓMO: evalúa el motor activo por llamada y consulta readiness real.
// POR QUÉ: conserva prompts, historial y permisos sin duplicar transportes (< 199 líneas).

import 'dart:async';
import 'package:http/http.dart' as http;
import 'cactus_inference_adapter.dart';
import 'external_api_inference_adapter.dart';
import 'inference_media_input.dart';
import 'ios_gguf_inference_adapter.dart';
import 'litert_inference_adapter.dart';
import 'llm_engine_client.dart';
import 'mnn_inference_adapter.dart';
part 'routed_native_generation.dart';
part 'routed_stream_generation.dart';
part 'routed_channel_status.part.dart';

class RoutedLlmEngineClient extends LLMEngineClient {
  final LLMEngineClient llama;
  final LiteRtInferenceAdapter liteRt;
  final MnnInferenceAdapter mnn;
  final CactusInferenceAdapter cactus;
  final IosGgufInferenceAdapter iosGguf;
  final ExternalApiInferenceAdapter? externalApi;
  final bool Function() useLiteRt;
  final bool Function() useMnn;
  final bool Function() useCactus;
  final bool Function() useIosGguf;
  final bool Function()? useExternalApi;

  RoutedLlmEngineClient({
    required this.llama,
    required this.liteRt,
    required this.mnn,
    required this.cactus,
    required this.iosGguf,
    required this.useLiteRt,
    required this.useMnn,
    required this.useCactus,
    required this.useIosGguf,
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
      iosGguf.hasActiveRequest ||
      llama.hasActiveStreamRequest;

  @override
  Future<bool> isOnline({
    int attempts = 5,
    Duration requestTimeout = const Duration(seconds: 5),
  }) => _routedIsOnline(attempts, requestTimeout);

  @override
  Future<bool> hasModel() => _routedHasModel();

  @override
  Future<RuntimeStatus> getStatus() => _routedGetStatus();

  @override
  Future<bool> cancelRequest(String requestId) =>
      _routedCancelRequest(requestId);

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
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        context: context,
        history: history,
        mediaInputs: mediaInputs,
        requestId: requestId,
        requestTimeout: requestTimeout,
      );
    }
    if (useLiteRt()) {
      return _generateLiteRt(
        requestId: requestId,
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        sessionId: sessionId,
        context: context,
        history: history,
        requestTimeout: requestTimeout,
      );
    }
    if (useMnn()) {
      return _generateMnn(
        sessionId: sessionId,
        requestId: requestId,
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        context: context,
        history: history,
        requestTimeout: requestTimeout,
        mediaInputs: mediaInputs,
      );
    }
    if (useCactus()) {
      return _generateCactus(
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        requestTimeout: requestTimeout,
      );
    }
    if (useIosGguf()) {
      return _generateIosGguf(
        requestId: requestId,
        prompt: prompt,
        temperature: temperature,
        maxTokens: maxTokens,
        context: context,
        history: history,
        mediaInputs: mediaInputs,
        requestTimeout: requestTimeout,
      );
    }
    return llama.generate(
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
      sessionId: sessionId,
      context: context,
      history: history,
      requestTimeout: requestTimeout,
      requestId: requestId,
      queuedAtMs: queuedAtMs,
      mediaInputs: mediaInputs,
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
  }) => _dispatchStream(
    prompt: prompt,
    temperature: temperature,
    topP: topP,
    maxTokens: maxTokens,
    sessionId: sessionId,
    context: context,
    history: history,
    requestId: requestId,
    mediaInputs: mediaInputs,
  );

  @override
  void dispose() {
    llama.dispose();
    super.dispose();
  }
}
