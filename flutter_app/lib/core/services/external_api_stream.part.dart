part of 'external_api_inference_adapter.dart';

/// Consume SSE de APIs y NDJSON de Ollama para emitir tokens conforme llegan del runtime.
Stream<LLMStreamToken> externalApiStreamTokens(
  ExternalApiInferenceAdapter adapter, {
  required String prompt,
  required double temperature,
  required int maxTokens,
  String? context,
  List<Map<String, String>>? history,
  List<InferenceMediaInput> mediaInputs = const [],
  String? requestId,
}) async* {
  final id = requestId ?? LLMEngineClient.newRequestId();
  if (adapter._config.usesAntigravityCli) {
    final result = await adapter.generate(
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
      context: context,
      history: history,
      mediaInputs: mediaInputs,
      requestId: id,
    );
    for (final word in RegExp(r'\S+\s*').allMatches(result.text)) {
      yield LLMStreamToken(content: word.group(0)!, stop: false);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    yield LLMStreamToken(content: '', stop: true, tps: result.tps);
    return;
  }
  final base = adapter._config.serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
  final localOllama = _isLocalOllamaUrl(base);
  final uri = localOllama
      ? _ollamaChatUri(base)
      : Uri.parse(
          base.endsWith('/v1')
              ? '$base/chat/completions'
              : '$base/v1/chat/completions',
        );
  final messages = await _buildCloudMessages(
    prompt: prompt,
    context: context,
    history: history,
    mediaInputs: mediaInputs,
  );
  final client = adapter._httpClients[id] = http.Client();
  adapter._activeRequests.add(id);
  var stopped = false;
  try {
    final request = http.Request('POST', uri)
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(
        localOllama
            ? {
                'model': adapter._config.apiModel,
                'messages': _ollamaMessages(messages),
                'stream': true,
                'think': false,
                'options': {
                  'temperature': temperature,
                  'num_predict': maxTokens,
                },
              }
            : {
                'model': adapter._config.apiModel,
                'messages': messages,
                'temperature': temperature,
                'max_tokens': maxTokens,
                'stream': true,
              },
      );
    if (adapter._config.apiKey.trim().isNotEmpty) {
      request.headers['Authorization'] =
          'Bearer ${adapter._config.apiKey.trim()}';
    }
    final response = await client
        .send(request)
        .timeout(const Duration(minutes: 5));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LLMEngineException(
        'API HTTP ${response.statusCode}: ${await response.stream.bytesToString()}',
      );
    }
    final lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines.timeout(const Duration(seconds: 240))) {
      if (!adapter._activeRequests.contains(id) ||
          (!localOllama && !line.startsWith('data:'))) {
        continue;
      }
      final data = localOllama ? line.trim() : line.substring(5).trim();
      if (data.isEmpty) {
        continue;
      }
      if (data == '[DONE]') {
        stopped = true;
        yield const LLMStreamToken(content: '', stop: true);
        break;
      }
      final frame = jsonDecode(data) as Map<String, dynamic>;
      if (localOllama) {
        if (frame['error'] != null) {
          throw LLMEngineException(frame['error'].toString());
        }
        final message = frame['message'] as Map<String, dynamic>?;
        final content = (message?['content'] ?? '').toString();
        if (content.isNotEmpty) {
          yield LLMStreamToken(content: content, stop: false);
        }
        if (frame['done'] == true) {
          stopped = true;
          yield LLMStreamToken(content: '', stop: true, tps: _ollamaTps(frame));
          break;
        }
        continue;
      }
      final choices = frame['choices'] as List? ?? const [];
      if (choices.isEmpty) {
        continue;
      }
      final choice = choices.first as Map<String, dynamic>;
      final delta = choice['delta'] as Map<String, dynamic>?;
      final content = (delta?['content'] ?? '').toString();
      if (content.isNotEmpty) {
        yield LLMStreamToken(content: content, stop: false);
      }
      if (choice['finish_reason'] != null) {
        stopped = true;
        yield const LLMStreamToken(content: '', stop: true);
        break;
      }
    }
    if (!stopped) {
      yield const LLMStreamToken(content: '', stop: true);
    }
  } catch (error) {
    if (adapter._activeRequests.contains(id)) {
      if (error is LLMEngineException) rethrow;
      throw LLMEngineException('Streaming API interrumpido: $error');
    }
  } finally {
    adapter._activeRequests.remove(id);
    adapter._httpClients.remove(id)?.close();
  }
}

/// Detecta el servidor Ollama local sin afectar endpoints externos con formato OpenAI.
bool _isLocalOllamaUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.port == 11434 &&
      (uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1');
}

/// Convierte `/v1` de la URL guardada al endpoint nativo de chat de Ollama.
Uri _ollamaChatUri(String base) =>
    Uri.parse('${base.replaceFirst(RegExp(r'/v1$'), '')}/api/chat');

/// Adapta bloques multimodales OpenAI a los mensajes que consume Ollama `/api/chat`.
List<Map<String, dynamic>> _ollamaMessages(
  List<Map<String, dynamic>> messages,
) => [for (final message in messages) _ollamaMessage(message)];

/// Extrae texto e imágenes base64 para un mensaje del protocolo local.
Map<String, dynamic> _ollamaMessage(Map<String, dynamic> message) {
  final content = message['content'];
  final text = <String>[];
  final images = <String>[];
  if (content is List) {
    for (final block in content.whereType<Map>()) {
      if (block['type'] == 'text') text.add(block['text'].toString());
      final url = (block['image_url'] as Map?)?['url']?.toString() ?? '';
      if (url.startsWith('data:') && url.contains(',')) {
        images.add(url.substring(url.indexOf(',') + 1));
      }
    }
  } else if (content != null) {
    text.add(content.toString());
  }
  return {
    'role': message['role'] ?? 'user',
    'content': text.join('\n'),
    if (images.isNotEmpty) 'images': images,
  };
}

/// Convierte nanosegundos de evalDuration al TPS reportado en el token final.
double? _ollamaTps(Map<String, dynamic> frame) {
  final count = (frame['eval_count'] as num?)?.toDouble();
  final nanos = (frame['eval_duration'] as num?)?.toDouble();
  return count == null || nanos == null || nanos <= 0
      ? null
      : count * 1e9 / nanos;
}
