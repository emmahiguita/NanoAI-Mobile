/// Modelos de configuración, catálogo de proveedores API y excepción tipada.
library;

/// Proveedores soportados para inferencia remota (además del modo local GGUF/LiteRT).
enum ApiProviderKind {
  local,
  openAi,
  anthropic,
  gemini,
  deepSeek,
  groq,
  openRouter,
  openAiCompatible,
}

/// Metadatos por defecto (etiqueta, modelo inicial y URL base) de cada proveedor.
extension ApiProviderKindDetails on ApiProviderKind {
  String get label => switch (this) {
    ApiProviderKind.local => 'Nano local',
    ApiProviderKind.openAi => 'OpenAI / Codex',
    ApiProviderKind.anthropic => 'Claude / Anthropic',
    ApiProviderKind.gemini => 'Gemini',
    ApiProviderKind.deepSeek => 'DeepSeek',
    ApiProviderKind.groq => 'Groq',
    ApiProviderKind.openRouter => 'OpenRouter',
    ApiProviderKind.openAiCompatible => 'Endpoint compatible',
  };

  String get defaultModel => switch (this) {
    ApiProviderKind.local => '',
    ApiProviderKind.openAi => 'gpt-5.6',
    ApiProviderKind.anthropic => 'claude-sonnet-5',
    ApiProviderKind.gemini => 'gemini-3.8-flash',
    ApiProviderKind.deepSeek => 'deepseek-flash',
    ApiProviderKind.groq => 'openai/gpt-oss-20b',
    ApiProviderKind.openRouter => 'openai/gpt-oss-20b',
    ApiProviderKind.openAiCompatible => '',
  };

  String get defaultBaseUrl => switch (this) {
    ApiProviderKind.local => '',
    ApiProviderKind.openAi => 'https://api.openai.com/v1',
    ApiProviderKind.anthropic => 'https://api.anthropic.com',
    ApiProviderKind.gemini =>
      'https://generativelanguage.googleapis.com/v1beta',
    ApiProviderKind.deepSeek => 'https://api.deepseek.com',
    ApiProviderKind.groq => 'https://api.groq.com/openai/v1',
    ApiProviderKind.openRouter => 'https://openrouter.ai/api/v1',
    ApiProviderKind.openAiCompatible => '',
  };
}

/// Configuración inmutable del proveedor activo (sin exponer la clave en memoria larga).
final class ApiProviderConfig {
  const ApiProviderConfig({
    required this.provider,
    required this.model,
    required this.baseUrl,
    required this.hasApiKey,
  });

  final ApiProviderKind provider;
  final String model;
  final String baseUrl;
  final bool hasApiKey;

  ApiProviderConfig copyWith({
    ApiProviderKind? provider,
    String? model,
    String? baseUrl,
    bool? hasApiKey,
  }) => ApiProviderConfig(
    provider: provider ?? this.provider,
    model: model ?? this.model,
    baseUrl: baseUrl ?? this.baseUrl,
    hasApiKey: hasApiKey ?? this.hasApiKey,
  );
}

/// Excepción controlada para errores de configuración, red o respuesta HTTP de APIs.
final class ApiProviderException implements Exception {
  const ApiProviderException(this.message);

  final String message;

  @override
  String toString() => message;
}
