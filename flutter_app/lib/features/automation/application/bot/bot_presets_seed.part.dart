part of 'bot_repository.dart';

/// Presets de automatización avanzada (Hermes/MCP, Radar Viral y Analista)
/// sembrados de forma idempotente sin sobrescribir bots del usuario (< 120 líneas).
extension _BotPresetsSeed on BotRepository {
  /// Registra los bots de automatización si aún no existen en el registro.
  Future<bool> _ensureAutomationPresets() async {
    final now = DateTime.now();
    final presets = <BotDefinition>[
      BotDefinition(
        id: 'bot_hermes_bridge',
        name: 'Conector Externo (Hermes / MCP)',
        role: BotRole.assistant,
        description:
            'Delega tareas complejas a Hermes Agent o servidores MCP externos y coordina respuestas con Linux.',
        goal:
            'Orquestar peticiones hacia servidores MCP conectados mediante mcp.read/mcp.device y reportar resultados verificados.',
        enabled: true,
        channels: const ['terminal', 'app_ui'],
        skillIds: const [
          'skill_mcp',
          'skill_linux',
        ],
        permissions: const BotPermissions(
          allowLinuxExec: true,
          allowAndroidUiAutomation: false,
          allowBrowserAutomation: false,
          allowMessagingSend: false,
          allowFileSystemRead: true,
          allowFileSystemWrite: true,
          blockedTools: ['mcp.privileged'],
        ),
        policies: const {
          'requerir_confirmacion_escritura': 'true',
          'no_inventar_salidas_mcp': 'true',
        },
        createdAt: now,
        updatedAt: now,
      ),
      BotDefinition(
        id: 'bot_viral_radar',
        name: 'Radar Viral (X / Web)',
        role: BotRole.assistant,
        description:
            'Explora redes y portales desde Nano Browser para detectar tendencias virales sin duplicar temas vistos.',
        goal:
            'Navegar fuentes web solicitadas, extraer titulares o hilos relevantes del DOM y guardar hallazgos sin repetir temas previos.',
        enabled: true,
        channels: const ['terminal', 'app_ui'],
        skillIds: const [
          'skill_browser',
          'skill_memory',
        ],
        permissions: const BotPermissions(
          allowLinuxExec: false,
          allowAndroidUiAutomation: false,
          allowBrowserAutomation: true,
          allowMessagingSend: false,
          allowFileSystemRead: true,
          allowFileSystemWrite: true,
        ),
        policies: const {
          'solo_lectura_y_extraccion': 'true',
          'evitar_duplicados_memoria': 'true',
        },
        createdAt: now,
        updatedAt: now,
      ),
      BotDefinition(
        id: 'bot_info_analyst',
        name: 'Analista de Información',
        role: BotRole.assistant,
        description:
            'Procesa datos recopilados en Linux/Python, resume patrones clave y entrega reportes accionables.',
        goal:
            'Leer datos crudos, detectar patrones o anomalías con Python/LLM, guardar aprendizajes y entregar un reporte claro.',
        enabled: true,
        channels: const ['terminal', 'app_ui', 'whatsapp'],
        skillIds: const [
          'skill_document_intelligence',
          'skill_linux',
          'skill_memory',
          'skill_whatsapp',
        ],
        permissions: const BotPermissions(
          allowLinuxExec: true,
          allowAndroidUiAutomation: false,
          allowBrowserAutomation: false,
          allowMessagingSend: true,
          allowFileSystemRead: true,
          allowFileSystemWrite: true,
        ),
        policies: const {
          'citar_fuentes_locales': 'true',
          'confirmar_envio_externo': 'true',
        },
        createdAt: now,
        updatedAt: now,
      ),
      BotDefinition(
        id: 'bot_document_analyst',
        name: 'Analista Documental, Lógico & Matemático',
        role: BotRole.assistant,
        description:
            'Escanea PDFs/imágenes/datos, analiza lingüística y lógica, verifica cálculos y redacta informes o PDFs.',
        goal:
            'Escanear documentos con OCR/lector local, auditar consistencia lógica y matemática, resumir y redactar entregables verificados.',
        enabled: true,
        channels: const ['terminal', 'app_ui', 'whatsapp'],
        skillIds: const [
          'skill_document_intelligence',
          'skill_mcp',
          'skill_memory',
          'skill_whatsapp',
        ],
        permissions: const BotPermissions(
          allowLinuxExec: false,
          allowAndroidUiAutomation: false,
          allowBrowserAutomation: false,
          allowMessagingSend: true,
          allowFileSystemRead: true,
          allowFileSystemWrite: true,
        ),
        policies: const {
          'verificar_calculos_deterministas': 'true',
          'citar_fuentes_locales': 'true',
        },
        createdAt: now,
        updatedAt: now,
      ),
    ];

    var added = false;
    for (final preset in presets) {
      if (!_cache.containsKey(preset.id)) {
        _cache[preset.id] = preset;
        added = true;
      }
    }
    if (added) {
      await _persist();
    }
    return added;
  }
}
