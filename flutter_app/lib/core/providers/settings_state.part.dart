part of 'settings_provider.dart';

// settings_state.part.dart — Estado inmutable de configuración de Nano AI.
//
// QUÉ HACE:
// Modela la entidad de datos inmutable que almacena todos los parámetros configurables
// de la aplicación (temas, inferencia de IA, autonomía de mensajería, voz y parámetros de vidrio).
//
// CÓMO FUNCIONA:
// Provee constructor constante con valores por defecto óptimos y método [copyWith]
// para emitir nuevos estados sin mutar el objeto anterior.
//
// POR QUÉ:
// Respeta el principio de inmutabilidad funcional en Flutter/Riverpod para evitar
// condiciones de carrera y asegurar rebuilds reactivos limpios (< 150 líneas, SOLID).

@immutable
class SettingsState {
  /// Tema visual activo: 'Negro y Azul', 'Negro y Violeta', 'Azul y Blanco',
  /// 'Violeta y Blanco', 'Gris Espacial' o 'Sistema'.
  final String themeMode;

  /// Parámetros de muestreo de inferencia LLM local.
  final double temperature;
  final double topP;
  final int maxTokens;

  /// Clave de autenticación para terminal de escritorio VNC móvil.
  final String vncPassword;
  final bool desktopMobileMode;

  /// Modo global del agente: asistido o autónomo.
  final AgentAutomationMode agentAutomationMode;

  /// Resolución de modelo de Automation (sameAsChat, specificModel o deterministicOnly).
  final AutomationModelMode automationModelMode;
  final String automationModelId;
  final String automationModelPath;

  /// Modelo seleccionado en el Chat de Nano para arranque offline rápido.
  final String chatModelId;
  final String chatModelPath;

  /// Gate de síntesis de voz (TTS) para respuestas habladas.
  final bool voiceEnabled;

  /// Personalidad 'contesta como yo' en respuestas automatizadas de WhatsApp.
  final bool waStyleEnabled;
  final String waStyleText;

  /// Pausa humana antes del despacho de mensajes (0 a 60 segundos).
  final int waReplyDelaySeconds;

  /// Nivel de autonomía del bot WhatsApp (disabled, suggestions, safeAuto, autonomous).
  final String? waAutonomyMode;

  /// Política de contactos objetivo: 'all' (todos) o 'selected' (específicos).
  final String waTargetContactsMode;

  /// Parámetros ópticos de GlassSurface (vidrio líquido hiperrealista).
  final bool glassEnabled;
  final double glassOpacity;
  final double glassClarity;
  final double glassBlur;

  /// Habilita el Modo Desarrollador y todas sus herramientas en builds release.
  final bool developerMode;

  const SettingsState({
    this.themeMode = 'Negro y Azul',
    this.temperature = 0.7,
    this.topP = 0.9,
    this.maxTokens = 2048,
    this.vncPassword = '',
    this.desktopMobileMode = true,
    this.agentAutomationMode = AgentAutomationMode.assisted,
    this.automationModelMode = AutomationModelMode.sameAsChat,
    this.automationModelId = '',
    this.automationModelPath = '',
    this.chatModelId = '',
    this.chatModelPath = '',
    this.voiceEnabled = true,
    this.waStyleEnabled = false,
    this.waStyleText = '',
    this.waReplyDelaySeconds = 0,
    this.waTargetContactsMode = 'selected',
    this.waAutonomyMode = 'autonomous',
    this.glassEnabled = true,
    this.glassOpacity = 0.70,
    this.glassClarity = 0.85,
    this.glassBlur = 18.0,
    this.developerMode = false,
  });

  /// QUÉ HACE: Crea una copia del estado modificando solo los parámetros provistos.
  /// CÓMO FUNCIONA: Usa el operador ternario `??` para preservar los valores previos.
  /// POR QUÉ: Permite mutaciones predecibles en la arquitectura de flujo unidireccional.
  SettingsState copyWith({
    String? themeMode,
    double? temperature,
    double? topP,
    int? maxTokens,
    String? vncPassword,
    bool? desktopMobileMode,
    AgentAutomationMode? agentAutomationMode,
    AutomationModelMode? automationModelMode,
    String? automationModelId,
    String? automationModelPath,
    String? chatModelId,
    String? chatModelPath,
    bool? voiceEnabled,
    bool? waStyleEnabled,
    String? waStyleText,
    int? waReplyDelaySeconds,
    String? waTargetContactsMode,
    String? waAutonomyMode,
    bool? glassEnabled,
    double? glassOpacity,
    double? glassClarity,
    double? glassBlur,
    bool? developerMode,
  }) => SettingsState(
    themeMode: themeMode ?? this.themeMode,
    temperature: temperature ?? this.temperature,
    topP: topP ?? this.topP,
    maxTokens: maxTokens ?? this.maxTokens,
    vncPassword: vncPassword ?? this.vncPassword,
    desktopMobileMode: desktopMobileMode ?? this.desktopMobileMode,
    agentAutomationMode: agentAutomationMode ?? this.agentAutomationMode,
    automationModelMode: automationModelMode ?? this.automationModelMode,
    automationModelId: automationModelId ?? this.automationModelId,
    automationModelPath: automationModelPath ?? this.automationModelPath,
    chatModelId: chatModelId ?? this.chatModelId,
    chatModelPath: chatModelPath ?? this.chatModelPath,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    waStyleEnabled: waStyleEnabled ?? this.waStyleEnabled,
    waStyleText: waStyleText ?? this.waStyleText,
    waReplyDelaySeconds: waReplyDelaySeconds ?? this.waReplyDelaySeconds,
    waTargetContactsMode: waTargetContactsMode ?? this.waTargetContactsMode,
    waAutonomyMode: waAutonomyMode ?? this.waAutonomyMode,
    glassEnabled: glassEnabled ?? this.glassEnabled,
    glassOpacity: glassOpacity ?? this.glassOpacity,
    glassClarity: glassClarity ?? this.glassClarity,
    glassBlur: glassBlur ?? this.glassBlur,
    developerMode: developerMode ?? this.developerMode,
  );
}
