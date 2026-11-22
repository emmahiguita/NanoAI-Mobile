part of 'settings_provider.dart';

// settings_repository.part.dart — Persistencia duradera de ajustes en SharedPreferences.
//
// QUÉ HACE:
// Gestiona la lectura y escritura atómica de la configuración global de Nano AI en almacenamiento
// persistente local del dispositivo (SharedPreferences con serialización JSON).
//
// CÓMO FUNCIONA:
// 1. [init]: Obtiene la instancia nativa de SharedPreferences del sistema operativo.
// 2. [load]: Deserializa el JSON persistido con validación defensiva y migración de esquemas
//    legacy (soporta 'Oscuro', 'Claro', 'Grisáceo', 'Negro y Violeta', 'Violeta y Blanco', etc.).
// 3. [save]: Escribe de forma asíncrona y atómica el estado serializado. Si falla el I/O,
//    lanza [StateError] para que el Notifier ejecute rollback en memoria (Fail-Safe PROD-01).
//
// POR QUÉ:
// Aplica el Principio de Responsabilidad Única (SRP) aislando la infraestructura de almacenamiento
// fuera de la lógica de presentación y del gestor de estado (< 130 líneas, SOLID).

class SettingsRepository {
  static const _k = 'nanoai_settings';
  late SharedPreferences _prefs;
  bool _ready = false;

  /// QUÉ HACE: Inicializa el canal hacia SharedPreferences nativo.
  /// CÓMO FUNCIONA: Consulta la API asíncrona de Android/iOS y marca [_ready = true].
  /// POR QUÉ: Evita llamadas concurrentes sin canal abierto.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _ready = true;
  }

  /// QUÉ HACE: Lee el documento JSON y construye el objeto inmutable [SettingsState].
  /// CÓMO FUNCIONA:
  /// - Resuelve identificadores legacy de modelos locales para no perder la selección.
  /// - Mapea de forma segura el modo de tema universal:
  ///   'Negro y Violeta', 'Violeta y Blanco', 'Azul y Blanco', 'Negro y Azul', 'Gris Espacial', 'Sistema'.
  /// - Sincroniza [waAutonomyMode] con el estado de autonomía global.
  /// POR QUÉ: Previene cierres inesperados por datos corruptos o migraciones parciales.
  Future<SettingsState> load() async {
    if (!_ready) await init();

    final legacyChatModelId = _prefs.getString('nanoai_active_model') ?? '';
    final legacyChatModelPath = _prefs.getString('nanoai_active_model_path') ?? '';
    final json = _prefs.getString(_k);

    if (json == null) {
      return SettingsState(
        chatModelId: legacyChatModelId,
        chatModelPath: legacyChatModelPath,
      );
    }

    try {
      final m = jsonDecode(json) as Map<String, dynamic>;
      final savedTheme = m['themeMode'] as String? ?? 'Negro y Azul';
      final validTheme = switch (savedTheme) {
        'Negro y Violeta' => 'Negro y Violeta',
        'Violeta y Blanco' => 'Violeta y Blanco',
        'Esmeralda y Blanco' => 'Esmeralda y Blanco',
        'Azul y Blanco' || 'Claro' => 'Azul y Blanco',
        'Gris Espacial' || 'Grisáceo' || 'Opaco' || 'Clásico' => 'Gris Espacial',
        'Sistema' => 'Sistema',
        _ => 'Negro y Azul',
      };

      return SettingsState(
        themeMode: validTheme,
        temperature: (m['temperature'] as num?)?.toDouble() ?? 0.7,
        topP: (m['topP'] as num?)?.toDouble() ?? 0.9,
        maxTokens: (m['maxTokens'] as num?)?.toInt() ?? 512,
        vncPassword: m['vncPassword'] as String? ?? '',
        desktopMobileMode: true,
        agentAutomationMode: AgentAutomationMode.fromName(
          m['agentAutomationMode'] as String?,
        ),
        automationModelMode: _modeFromName(m['automationModelMode'] as String?),
        automationModelId: m['automationModelId'] as String? ?? '',
        automationModelPath: m['automationModelPath'] as String? ?? '',
        chatModelId: m['chatModelId'] as String? ?? legacyChatModelId,
        chatModelPath: m['chatModelPath'] as String? ?? legacyChatModelPath,
        voiceEnabled: m['voiceEnabled'] as bool? ?? true,
        waStyleEnabled: m['waStyleEnabled'] as bool? ?? false,
        waStyleText: m['waStyleText'] as String? ?? '',
        waReplyDelaySeconds: (m['waReplyDelaySeconds'] as num?)?.toInt() ?? 0,
        waTargetContactsMode: m['waTargetContactsMode'] as String? ?? 'selected',
        waAutonomyMode: (AgentAutomationMode.fromName(m['agentAutomationMode'] as String?) ==
                    AgentAutomationMode.autonomous &&
                m['waAutonomyMode'] == 'suggestions')
            ? 'autonomous'
            : (m['waAutonomyMode'] as String? ?? 'autonomous'),
        glassEnabled: m['glassEnabled'] as bool? ?? true,
        glassOpacity: (m['glassOpacity'] as num?)?.toDouble() ?? 0.70,
        glassClarity: (m['glassClarity'] as num?)?.toDouble() ?? 0.85,
        glassBlur: (m['glassBlur'] as num?)?.toDouble() ?? 18.0,
        developerMode: m['developerMode'] as bool? ?? false,
      );
    } catch (_) {
      return SettingsState(
        chatModelId: legacyChatModelId,
        chatModelPath: legacyChatModelPath,
      );
    }
  }

  /// QUÉ HACE: Serializa y consolida en almacenamiento local el [SettingsState].
  /// CÓMO FUNCIONA: Convierte el mapa a cadena JSON y llama a `setString`. Lanza error si falla.
  /// POR QUÉ: Asegura que el estado persistido sea exactamente la fuente de verdad.
  Future<void> save(SettingsState s) async {
    if (!_ready) await init();
    final ok = await _prefs.setString(
      _k,
      jsonEncode({
        'themeMode': s.themeMode,
        'temperature': s.temperature,
        'topP': s.topP,
        'maxTokens': s.maxTokens,
        'vncPassword': s.vncPassword,
        'desktopMobileMode': s.desktopMobileMode,
        'agentAutomationMode': s.agentAutomationMode.name,
        'automationModelMode': s.automationModelMode.name,
        'automationModelId': s.automationModelId,
        'automationModelPath': s.automationModelPath,
        'chatModelId': s.chatModelId,
        'chatModelPath': s.chatModelPath,
        'voiceEnabled': s.voiceEnabled,
        'waStyleEnabled': s.waStyleEnabled,
        'waStyleText': s.waStyleText,
        'waReplyDelaySeconds': s.waReplyDelaySeconds,
        'waTargetContactsMode': s.waTargetContactsMode,
        'waAutonomyMode': s.waAutonomyMode,
        'glassEnabled': s.glassEnabled,
        'glassOpacity': s.glassOpacity,
        'glassClarity': s.glassClarity,
        'glassBlur': s.glassBlur,
        'developerMode': s.developerMode,
      }),
    );
    if (!ok) {
      throw StateError('Fallo al persistir SettingsState en SharedPreferences');
    }
  }
}

/// Inyector de dependencias Riverpod para el repositorio de configuración.
final settingsRepoProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(),
);
