// api_provider_openai_compat_adapter.dart — Adaptador REST Chat Completions compatible con OpenAI.
//
// QUÉ HACE:
// Envía historial, prompt e imágenes opcionales en formato `chat/completions` para
// proveedores compatibles (DeepSeek, Groq, OpenRouter y endpoints HTTPS personalizados).
//
// CÓMO FUNCIONA:
// Valida HTTPS si es endpoint personalizado, adapta `max_completion_tokens` para Groq
// y extrae el texto de `choices[0].message.content` (cadena o lista de fragmentos).
//
// POR QUÉ EXISTE:
// Mantiene `api_provider_adapters.dart` por debajo de 200 líneas aplicando SRP.
library;

import 'api_provider_http_client.dart';
import 'api_provider_models.dart';
import 'api_provider_vision_payload.dart';

const String nanoOpenAiCompatSystemInstruction =
    'Eres Nano AI, un asistente útil y claro. Responde en el idioma del usuario.';

/// Adaptador Chat Completions para DeepSeek, Groq, OpenRouter y endpoints compatibles.
Future<String> generateWithOpenAiCompatible({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required double temperature,
  required int maxTokens,
  List<EncodedVisionImage> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  if (config.provider == ApiProviderKind.openAiCompatible) {
    ApiProviderHttpClient.validateCustomHttpsEndpoint(baseUrl);
  }
  final userContent = images.isEmpty
      ? prompt
      : [
          {'type': 'text', 'text': prompt},
          for (final img in images)
            {
              'type': 'image_url',
              'image_url': {'url': 'data:${img.mimeType};base64,${img.base64Data}'},
            },
        ];
  final messages = <Map<String, dynamic>>[
    {'role': 'system', 'content': nanoOpenAiCompatSystemInstruction},
    ...history,
    {'role': 'user', 'content': userContent},
  ];
  final body = <String, dynamic>{
    'model': config.model.trim(),
    'messages': messages,
    'temperature': temperature.clamp(0, 2),
    if (config.provider == ApiProviderKind.groq)
      'max_completion_tokens': maxTokens.clamp(32, 16384)
    else
      'max_tokens': maxTokens.clamp(32, 16384),
  };
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/chat/completions'),
    headers: {
      'Authorization': 'Bearer ${apiKey.trim()}',
      'Content-Type': 'application/json',
    },
    body: body,
    provider: config.provider,
  );
  final choices = response['choices'];
  if (choices is! List || choices.isEmpty || choices.first is! Map) return '';
  final message = (choices.first as Map)['message'];
  final content = message is Map ? message['content'] : null;
  if (content is String) return content;
  if (content is List) {
    return content
        .whereType<Map>()
        .map((part) => part['text'] is String ? part['text'] as String : '')
        .join();
  }
  return '';
}
