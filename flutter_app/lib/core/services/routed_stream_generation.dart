part of 'routed_llm_engine_client.dart';

// Generación streaming nativa para LiteRT, MNN, Cactus, Cloud y llama.cpp.
extension _RoutedStreamGeneration on RoutedLlmEngineClient {
  ({Stream<LLMStreamToken> stream, http.Client client, String requestId})
  _dispatchStream({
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
          prompt: prompt,
          temperature: temperature,
          maxTokens: maxTokens,
          context: context,
          history: history,
          mediaInputs: mediaInputs,
          requestId: id,
        ),
        client: _NativeCancellationLease(() => externalApi!.cancel(id)),
        requestId: id,
      );
    }
    if (useLiteRt()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: liteRt.generateTokens(
          prompt: prompt,
          temperature: temperature,
          topP: topP,
          maxTokens: maxTokens,
          sessionId: sessionId,
          context: context,
          history: history,
          requestId: id,
        ),
        client: _NativeCancellationLease(() => liteRt.cancel(id)),
        requestId: id,
      );
    }
    if (useMnn()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: mnn.generateTokens(
          sessionId: sessionId,
          prompt: prompt,
          temperature: temperature,
          topP: topP,
          maxTokens: maxTokens,
          context: context,
          history: history,
          mediaInputs: mediaInputs,
          requestId: id,
        ),
        client: _NativeCancellationLease(() => mnn.cancel(id)),
        requestId: id,
      );
    }
    if (useCactus()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      return (
        stream: _streamCactus(prompt: prompt, maxTokens: maxTokens),
        client: _NativeCancellationLease(() => Future.value(true)),
        requestId: id,
      );
    }
    if (useIosGguf()) {
      final id = requestId ?? LLMEngineClient.newRequestId();
      if (mediaInputs.isNotEmpty) {
        return (
          stream: Stream<LLMStreamToken>.error(
            LLMEngineException(
              'GGUF iOS admite texto; aún no tiene entrada de imágenes.',
            ),
          ),
          client: _NativeCancellationLease(() => iosGguf.cancel(id)),
          requestId: id,
        );
      }
      return (
        stream: iosGguf.generateTokens(
          prompt: prompt,
          temperature: temperature,
          topP: topP,
          maxTokens: maxTokens,
          context: context,
          history: history,
          requestId: id,
        ),
        client: _NativeCancellationLease(() => iosGguf.cancel(id)),
        requestId: id,
      );
    }
    return llama.generateStream(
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
  }

  Stream<LLMStreamToken> _streamCactus({
    required String prompt,
    required int maxTokens,
  }) async* {
    final text = await cactus.generate(prompt: prompt, maxTokens: maxTokens);
    if (text != null && text.isNotEmpty) {
      yield LLMStreamToken(content: text, stop: false);
    }
    yield const LLMStreamToken(content: '', stop: true);
  }
}
