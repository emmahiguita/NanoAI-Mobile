part of 'external_api_inference_adapter.dart';

/// Ejecuta una generación OpenAI-compatible completa para APIs sin streaming.
extension _ExternalApiCloudGeneration on ExternalApiInferenceAdapter {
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
    final localOllama = _isLocalOllamaUrl(base);
    final endpoint = localOllama
        ? _ollamaChatUri(base)
        : Uri.parse(
            base.endsWith('/chat/completions')
                ? base
                : (base.endsWith('/v1')
                      ? '$base/chat/completions'
                      : '$base/v1/chat/completions'),
          );
    final messages = await _buildCloudMessages(
      prompt: prompt,
      context: context,
      history: history,
      mediaInputs: mediaInputs,
    );
    final client = _httpClients[requestId] = http.Client();
    final watch = Stopwatch()..start();
    try {
      final model = _config.apiModel.trim().isEmpty
          ? 'gpt-4o-mini'
          : _config.apiModel.trim();
      final response = await client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              if (_config.apiKey.trim().isNotEmpty)
                'Authorization': 'Bearer ${_config.apiKey.trim()}',
            },
            body: jsonEncode(
              localOllama
                  ? {
                      'model': model,
                      'messages': _ollamaMessages(messages),
                      'stream': false,
                      'think': false,
                      'options': {
                        'temperature': temperature,
                        'num_predict': maxTokens,
                      },
                    }
                  : {
                      'model': model,
                      'messages': messages,
                      'temperature': temperature,
                      'max_tokens': maxTokens,
                    },
            ),
          )
          .timeout(timeout);
      watch.stop();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw LLMEngineException(
          'API HTTP ${response.statusCode}: ${response.body}',
        );
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (localOllama && decoded['error'] != null) {
        throw LLMEngineException(decoded['error'].toString());
      }
      if (localOllama) {
        final message = decoded['message'] as Map<String, dynamic>?;
        return LLMResult(
          text: (message?['content'] ?? '').toString().trim(),
          tps: _ollamaTps(decoded),
        );
      }
      final choices = decoded['choices'] as List?;
      final first = choices != null && choices.isNotEmpty
          ? choices.first as Map<String, dynamic>
          : null;
      final message = first?['message'] as Map<String, dynamic>?;
      final text = (message?['content'] ?? first?['text'] ?? '')
          .toString()
          .trim();
      final seconds = (watch.elapsedMilliseconds / 1000.0).clamp(0.1, 3600.0);
      return LLMResult(text: text, tps: (text.length / 4.0) / seconds);
    } finally {
      _httpClients.remove(requestId)?.close();
    }
  }
}
