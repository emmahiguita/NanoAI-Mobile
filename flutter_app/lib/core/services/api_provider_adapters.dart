// api_provider_adapters.dart — Adaptadores REST multimodales (OpenAI, Anthropic, Gemini, Compat).
//
// QUÉ HACE:
// Envía solicitudes de texto e imágenes reales ([ApiVisionImageInput]) hacia los 4
// protocolos REST soportados por Nano AI y extrae la respuesta textual resultante.
//
// CÓMO FUNCIONA:
// Delega la serialización de imágenes Base64 a [ApiVisionPayloadBuilder] y el envío
// HTTP con reintentos/timeout a [ApiProviderHttpClient].
//
// POR QUÉ:
// Habilita visión multimodal nativa en todos los proveedores en la nube (< 200 líneas, SRP).
library;

import 'api_provider_http_client.dart';
import 'api_provider_models.dart';
import 'api_provider_vision_payload.dart';

const String _nanoSystemInstruction =
    'Eres Nano AI, un asistente útil y claro. Responde en el idioma del usuario.';

Future<String> generateWithOpenAi({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required int maxTokens,
  List<ApiVisionImageInput> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/responses'),
    headers: {
      'Authorization': 'Bearer ${apiKey.trim()}',
      'Content-Type': 'application/json',
    },
    body: {
      'model': config.model.trim(),
      'instructions': _nanoSystemInstruction,
      'input': [
        ...history,
        {'role': 'user', 'content': ApiVisionPayloadBuilder.openAiUserContent(prompt, images)},
      ],
      'max_output_tokens': maxTokens.clamp(32, 8192),
    },
    provider: config.provider,
  );
  final directText = response['output_text'];
  if (directText is String && directText.trim().isNotEmpty) return directText;
  final output = response['output'];
  if (output is! List) return '';
  final chunks = <String>[];
  for (final item in output.whereType<Map>()) {
    final content = item['content'];
    if (content is! List) continue;
    for (final part in content.whereType<Map>()) {
      if (part['type'] == 'output_text' && part['text'] is String) {
        chunks.add(part['text'] as String);
      }
    }
  }
  return chunks.join();
}

Future<String> generateWithAnthropic({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required int maxTokens,
  List<ApiVisionImageInput> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/v1/messages'),
    headers: {
      'x-api-key': apiKey.trim(),
      'anthropic-version': '2023-06-01',
      'Content-Type': 'application/json',
    },
    body: {
      'model': config.model.trim(),
      'max_tokens': maxTokens.clamp(32, 8192),
      'system': _nanoSystemInstruction,
      'messages': [
        ...history,
        {'role': 'user', 'content': ApiVisionPayloadBuilder.anthropicUserContent(prompt, images)},
      ],
    },
    provider: config.provider,
  );
  final content = response['content'];
  if (content is! List) return '';
  return content
      .whereType<Map>()
      .where((part) => part['type'] == 'text')
      .map((part) => part['text'] is String ? part['text'] as String : '')
      .join();
}

Future<String> generateWithGemini({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required double temperature,
  required int maxTokens,
  List<ApiVisionImageInput> images = const [],
}) async {
  final model = Uri.encodeComponent(config.model.trim());
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/models/$model:generateContent'),
    headers: {'x-goog-api-key': apiKey.trim(), 'Content-Type': 'application/json'},
    body: {
      'systemInstruction': {'parts': [{'text': _nanoSystemInstruction}]},
      'contents': [
        ...history.map((m) => {
          'role': m['role'] == 'assistant' ? 'model' : 'user',
          'parts': [{'text': m['content']}],
        }),
        {'role': 'user', 'parts': ApiVisionPayloadBuilder.geminiUserParts(prompt, images)},
      ],
      'generationConfig': {
        'temperature': temperature.clamp(0, 2),
        'maxOutputTokens': maxTokens.clamp(32, 8192),
      },
    },
    provider: config.provider,
  );
  final candidates = response['candidates'];
  if (candidates is! List || candidates.isEmpty) return '';
  final content = candidates.first is Map ? (candidates.first as Map)['content'] : null;
  final parts = content is Map ? content['parts'] : null;
  if (parts is! List) return '';
  return parts.whereType<Map>().map((p) => p['text'] is String ? p['text'] as String : '').join();
}

Future<String> generateWithOpenAiCompatible({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required double temperature,
  required int maxTokens,
  List<ApiVisionImageInput> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  if (config.provider == ApiProviderKind.openAiCompatible) {
    ApiProviderHttpClient.validateCustomHttpsEndpoint(baseUrl);
  }
  final messages = <Map<String, dynamic>>[
    {'role': 'system', 'content': _nanoSystemInstruction},
    ...history,
    {'role': 'user', 'content': ApiVisionPayloadBuilder.openAiCompatibleUserContent(prompt, images)},
  ];
  final body = <String, dynamic>{
    'model': config.model.trim(),
    'messages': messages,
    'temperature': temperature.clamp(0, 2),
    if (config.provider == ApiProviderKind.groq)
      'max_completion_tokens': maxTokens.clamp(32, 8192)
    else
      'max_tokens': maxTokens.clamp(32, 8192),
  };
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/chat/completions'),
    headers: {'Authorization': 'Bearer ${apiKey.trim()}', 'Content-Type': 'application/json'},
    body: body,
    provider: config.provider,
  );
  final choices = response['choices'];
  if (choices is! List || choices.isEmpty || choices.first is! Map) return '';
  final message = (choices.first as Map)['message'];
  final content = message is Map ? message['content'] : null;
  if (content is String) return content;
  if (content is List) {
    return content.whereType<Map>().map((p) => p['text'] is String ? p['text'] as String : '').join();
  }
  return '';
}
