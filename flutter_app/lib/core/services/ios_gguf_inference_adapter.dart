// Conecta modelos GGUF con llama.cpp sobre el framework iOS oficial del paquete.
import 'dart:async';
import 'dart:io';

import 'package:llama_cpp_dart/llama_cpp_dart.dart';

import 'generative_inference_port.dart';
import 'ios_gguf_prompt_budget.dart';
import 'ios_gguf_request.dart';
import 'ios_gguf_turn_runner.dart';
import 'llm_engine_client.dart';

/// Ejecuta GGUF local en iOS 14+ manteniendo los canales nativos de Android intactos.
final class IosGgufInferenceAdapter implements GenerativeInferencePort {
  LlamaEngine? _engine;
  String? _modelPath;
  final Map<String, IosGgufRequest> _requests = {};

  @override
  String get providerId => 'local_llama_cpp_ios';
  @override
  bool get isConfigured => _engine != null && _modelPath != null;
  String? get modelPath => _modelPath;
  bool get hasActiveRequest => _requests.isNotEmpty;
  bool ownsRequest(String id) => _requests.containsKey(id);

  /// Carga el GGUF desde sandbox y deja Metal como acelerador preferido.
  ///
  /// `nCtx` de 4096 cubre system + historial + respuesta; con 2048 el prefill
  /// fallaba en cuanto la conversación pasaba de ~2100 tokens. `nBatch` 256
  /// mantiene el prefill troceado sin reservar una caché KV excesiva.
  Future<bool> initialize({required String modelPath}) async {
    final file = File(modelPath);
    if (!await file.exists() || await file.length() == 0) return false;
    if (_modelPath == modelPath && _engine != null) return true;
    await release();
    final engine = await LlamaEngine.spawnFromProcess(
      modelParams: ModelParams(path: modelPath, gpuLayers: -1),
      contextParams: ContextParams.mobile(
        nCtx: IosGgufPromptBudget.defaultContextWindow,
        nBatch: 256,
        nUbatch: 128,
      ),
    );
    _engine = engine;
    _modelPath = modelPath;
    return true;
  }

  /// Confirma la existencia del archivo y el worker nativo activo.
  Future<bool> isReady() async =>
      _engine != null && _modelPath != null && await File(_modelPath!).exists();

  /// Libera streams, sesiones y los pesos nativos del proceso.
  Future<bool> release() async {
    for (final id in _requests.keys.toList(growable: false)) {
      await cancel(id);
    }
    final engine = _engine;
    _engine = null;
    _modelPath = null;
    if (engine != null) await engine.dispose();
    return true;
  }

  /// Emite tokens por solicitud y adapta historial/contexto al chat template del GGUF.
  Stream<LLMStreamToken> generateTokens({
    required String prompt,
    double temperature = 0.3,
    double topP = 0.95,
    int maxTokens = 320,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
  }) {
    final engine = _engine;
    if (engine == null) {
      return Stream<LLMStreamToken>.error(
        StateError('El motor GGUF de iOS no está cargado.'),
      );
    }
    if (_requests.isNotEmpty) {
      return Stream<LLMStreamToken>.error(
        StateError('llama.cpp ya está generando una respuesta.'),
      );
    }
    final id = requestId ?? LLMEngineClient.newRequestId();
    final output = StreamController<LLMStreamToken>();
    final request = IosGgufRequest(output);
    _requests[id] = request;
    final safeMaxTokens = maxTokens
        .clamp(16, IosGgufPromptBudget.defaultContextWindow - 128)
        .toInt();
    output.onListen = () => unawaited(
      IosGgufTurnRunner(
        engine: engine,
        request: request,
        onFinished: () => _finishRequest(id, request),
      ).run(
        prompt: prompt,
        temperature: temperature,
        topP: topP,
        maxTokens: safeMaxTokens,
        context: context,
        history: history,
      ),
    );
    output.onCancel = () => unawaited(cancel(id));
    return output.stream;
  }

  /// Cancela únicamente el request indicado y libera su sesión de chat.
  Future<bool> cancel(String requestId) async {
    final request = _requests.remove(requestId);
    if (request == null) return false;
    await request.subscription?.cancel();
    await request.releaseChat();
    if (!request.output.isClosed) await request.output.close();
    return true;
  }

  /// Completa el ciclo de vida de un stream terminado normalmente.
  Future<void> _finishRequest(String id, IosGgufRequest request) async {
    if (!identical(_requests[id], request)) return;
    _requests.remove(id);
    await request.releaseChat();
    if (!request.output.isClosed) await request.output.close();
  }

  /// Reúne el stream para los consumidores que solicitan una respuesta completa.
  @override
  Future<String?> generate({
    required String prompt,
    double temperature = 0.3,
    int maxTokens = 320,
  }) async {
    final text = StringBuffer();
    await for (final token in generateTokens(
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
    )) {
      if (!token.stop) text.write(token.content);
    }
    return text.toString();
  }
}
