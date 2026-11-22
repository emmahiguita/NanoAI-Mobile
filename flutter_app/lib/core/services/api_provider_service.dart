/// Servicio de chat REST directo para proveedores en la nube (OpenAI, Anthropic,
/// Gemini, DeepSeek, Groq, OpenRouter y endpoints compatibles OpenAI).
///
/// Reexporta modelos y store para mantener compatibilidad total con los callers.
library;

import 'package:http/http.dart' as http;
import 'api_provider_adapters.dart';
import 'api_provider_http_client.dart';
import 'api_provider_models.dart';
import 'api_provider_settings_store.dart';
import 'api_provider_vision_payload.dart';

export 'api_provider_models.dart';
export 'api_provider_settings_store.dart';

/// Cliente REST directo para el chat móvil sin registrar prompts ni credenciales.
final class ApiProviderChatService {
  ApiProviderChatService({
    required ApiProviderSettingsStore store,
    http.Client? client,
    Duration requestTimeout = const Duration(seconds: 45),
  }) : _store = store,
       _httpClient = ApiProviderHttpClient(
         client: client,
         requestTimeout: requestTimeout,
       );

  final ApiProviderSettingsStore _store;
  final ApiProviderHttpClient _httpClient;

  void close() => _httpClient.close();

  /// Genera una respuesta de texto o multimodal usando el proveedor configurado.
  Future<String> generate({
    required String prompt,
    List<Map<String, String>> history = const [],
    List<String> imagePaths = const [],
    double temperature = 0.7,
    int maxTokens = 1024,
    ApiProviderConfig? configOverride,
    String? apiKeyOverride,
  }) async {
    if (_httpClient.isClosed) {
      throw const ApiProviderException('Cliente API cerrado.');
    }
    final config = configOverride ?? await _store.load();
    if (config.provider == ApiProviderKind.local) {
      throw const ApiProviderException(
        'El chat está configurado en modo local.',
      );
    }
    final apiKey = apiKeyOverride ?? await _store.readApiKey(config.provider);
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw ApiProviderException(
        'Agrega la clave de ${config.provider.label} en MCP & Skills > Tienda e Inyección.',
      );
    }
    if (config.model.trim().isEmpty) {
      throw ApiProviderException(
        'Escribe el identificador del modelo de ${config.provider.label}.',
      );
    }

    final safeHistory = history
        .where((message) => message['content']?.trim().isNotEmpty ?? false)
        .map(
          (message) => {
            'role': message['role'] == 'assistant' ? 'assistant' : 'user',
            'content': message['content']!.trim(),
          },
        )
        .toList(growable: false);
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      throw const ApiProviderException('El mensaje no puede estar vacío.');
    }
    final images = imagePaths.isEmpty
        ? const <EncodedVisionImage>[]
        : await ApiProviderVisionPayload.encodeFiles(imagePaths);

    final result = switch (config.provider) {
      ApiProviderKind.local => throw const ApiProviderException(
        'El chat está configurado en modo local.',
      ),
      ApiProviderKind.openAi => await generateWithOpenAi(
        httpClient: _httpClient,
        config: config,
        apiKey: apiKey,
        prompt: cleanPrompt,
        history: safeHistory,
        maxTokens: maxTokens,
        images: images,
      ),
      ApiProviderKind.anthropic => await generateWithAnthropic(
        httpClient: _httpClient,
        config: config,
        apiKey: apiKey,
        prompt: cleanPrompt,
        history: safeHistory,
        maxTokens: maxTokens,
        images: images,
      ),
      ApiProviderKind.gemini => await generateWithGemini(
        httpClient: _httpClient,
        config: config,
        apiKey: apiKey,
        prompt: cleanPrompt,
        history: safeHistory,
        temperature: temperature,
        maxTokens: maxTokens,
        images: images,
      ),
      ApiProviderKind.deepSeek ||
      ApiProviderKind.groq ||
      ApiProviderKind.openRouter ||
      ApiProviderKind.openAiCompatible => await generateWithOpenAiCompatible(
        httpClient: _httpClient,
        config: config,
        apiKey: apiKey,
        prompt: cleanPrompt,
        history: safeHistory,
        temperature: temperature,
        maxTokens: maxTokens,
        images: images,
      ),
    };
    if (result.trim().isEmpty) {
      throw ApiProviderException(
        '${config.provider.label} respondió sin texto. Revisa el modelo y los permisos de la clave.',
      );
    }
    return result.trim();
  }

  /// Prueba rápida de conectividad con el proveedor configurado.
  Future<String> testConnection() => generate(
    prompt: 'Responde exactamente: conexión API correcta.',
    maxTokens: 32,
  );
}
