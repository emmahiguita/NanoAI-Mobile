/// Adaptadores de protocolo REST para OpenAI, Anthropic, Gemini y compatibles OpenAI.
library;

import 'api_provider_http_client.dart';
import 'api_provider_models.dart';
import 'api_provider_vision_payload.dart';

const String _nanoSystemInstruction =
    'Eres Nano AI, un asistente útil y claro. Responde en el idioma del usuario.';

/// Adaptador OpenAI Responses API (`POST /responses`).
Future<String> generateWithOpenAi({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required int maxTokens,
  List<EncodedVisionImage> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final userContent = images.isEmpty
      ? prompt
      : [
          {'type': 'input_text', 'text': prompt},
          for (final img in images)
            {
              'type': 'input_image',
              'image_url': 'data:${img.mimeType};base64,${img.base64Data}',
            },
        ];
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/responses'),
    headers: {
      'Authorization': 'Bearer ${apiKey.trim()}',
      'Content-Type': 'application/json',
    },
    body: {
      'model': config.model.trim(),
      'instructions': _nanoSystemInstruction,
      'input': [...history, {'role': 'user', 'content': userContent}],
      'max_output_tokens': maxTokens.clamp(32, 8192),
    },
    provider: config.provider,
  );
  final directText = response['output_text'];
  if (directText is String && directText.trim().isNotEmpty) return directText;
  final output = response['output'];
  if (output is List) {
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
  return '';
}

/// Adaptador Anthropic Messages API (`POST /v1/messages`).
Future<String> generateWithAnthropic({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required int maxTokens,
  List<EncodedVisionImage> images = const [],
}) async {
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final userContent = images.isEmpty
      ? prompt
      : [
          for (final img in images)
            {
              'type': 'image',
              'source': {
                'type': 'base64',
                'media_type': img.mimeType,
                'data': img.base64Data,
              },
            },
          {'type': 'text', 'text': prompt},
        ];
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
      'messages': [...history, {'role': 'user', 'content': userContent}],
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

/// Adaptador Google Gemini (`POST /models/<model>:generateContent`).
Future<String> generateWithGemini({
  required ApiProviderHttpClient httpClient,
  required ApiProviderConfig config,
  required String apiKey,
  required String prompt,
  required List<Map<String, dynamic>> history,
  required double temperature,
  required int maxTokens,
  List<EncodedVisionImage> images = const [],
}) async {
  final model = Uri.encodeComponent(config.model.trim());
  final baseUrl = ApiProviderHttpClient.trimTrailingSlash(config.baseUrl);
  final userParts = <Map<String, dynamic>>[
    for (final img in images)
      {
        'inlineData': {'mimeType': img.mimeType, 'data': img.base64Data},
      },
    {'text': prompt},
  ];
  final response = await httpClient.postJson(
    uri: Uri.parse('$baseUrl/models/$model:generateContent'),
    headers: {
      'x-goog-api-key': apiKey.trim(),
      'Content-Type': 'application/json',
    },
    body: {
      'systemInstruction': {
        'parts': [{'text': _nanoSystemInstruction}],
      },
      'contents': [
        ...history.map(
          (message) => {
            'role': message['role'] == 'assistant' ? 'model' : 'user',
            'parts': [{'text': message['content']}],
          },
        ),
        {'role': 'user', 'parts': userParts},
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
  return parts
      .whereType<Map>()
      .map((part) => part['text'] is String ? part['text'] as String : '')
      .join();
}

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
    {'role': 'system', 'content': _nanoSystemInstruction},
    ...history,
    {'role': 'user', 'content': userContent},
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
