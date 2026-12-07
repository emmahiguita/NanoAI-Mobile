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
        skillIds: const ['skill_mcp', 'skill_linux'],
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
        skillIds: const ['skill_browser', 'skill_memory'],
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
      BotAuditorPresets.cybersecurity(now),
      BotDefinition(
        id: 'bot_multi_ai_researcher',
        name: 'Investigador Multi-IA (Consejo + Web)',
        role: BotRole.assistant,
        description:
            'Consulta ChatGPT, Gemini, Claude y DeepSeek en Nano Browser, cruza fuentes web y genera reportes PDF.',
        goal:
            'Investigar temas con browser.search y browser.ai.ask, contrastar respuestas de proveedores IA externos y entregar síntesis verificadas.',
        enabled: true,
        channels: const ['terminal', 'app_ui'],
        skillIds: const [
          'skill_browser_ai',
          'skill_browser',
          'skill_document_intelligence',
          'skill_memory',
        ],
        permissions: const BotPermissions(
          allowBrowserAutomation: true,
          allowMessagingSend: false,
          allowFileSystemWrite: true,
        ),
        policies: const {
          'contrastar_fuentes_antes_de_concluir': 'true',
          'no_inventar_citas_ni_respuestas_ia': 'true',
        },
        createdAt: now,
        updatedAt: now,
      ),
      ...BotAuditorPresets.extra(now),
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

  /// Migra perfiles auditores en caché para incorporar `skill_security`, `skill_browser_ai` y `skill_memory`.
  Future<bool> _migrateSecuritySkills() async {
    const v2Key = 'nano_auditor_skills_v2_migrated';
    const requiredSkills = ['skill_security', 'skill_browser_ai', 'skill_memory'];
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(v2Key) == true) return false;
    var changed = false;
    for (final id in ['bot_cybersecurity_auditor', 'bot_web_bug_nav_auditor']) {
      final bot = _cache[id];
      if (bot == null) continue;
      final missing = requiredSkills.where((s) => !bot.skillIds.contains(s)).toList();
      if (missing.isEmpty) continue;
      _cache[id] = bot.copyWith(skillIds: [...bot.skillIds, ...missing]);
      changed = true;
    }
    if (changed && !await _persist()) return false;
    await prefs.setBool(v2Key, true);
    await prefs.setBool(BotRepository._securitySkillMigrationKey, true);
    return changed;
  }
}
