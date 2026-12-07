// bot_auditor_presets.dart — Presets especializados de auditoría web, bugs y navegación.
// QUÉ HACE: Define el bot oficial `bot_web_bug_nav_auditor` (Auditor Web, Bugs & Navegación)
//   combinando Nano Browser (DOM/DevTools/Consola) y Alpine Linux (`curl`, `dig`, `openssl`).
// CÓMO FUNCIONA: Devuelve una lista inmutable de [BotDefinition] lista para inyectarse en
//   `bot_presets_seed.part.dart` sin superar el límite estricto de 200 líneas.
// POR QUÉ EXISTE: Separa presets especializados por SRP y mantiene el seed limpio (< 60L).
library;

import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_permissions.dart';
import '../../domain/bot/bot_role.dart';

/// Fábrica de presets adicionales de auditoría técnica (Web, Bugs y Algoritmo de Navegación).
abstract final class BotAuditorPresets {
  /// Construye el auditor principal con sus herramientas nativas y permisos defensivos.
  static BotDefinition cybersecurity(DateTime now) => BotDefinition(
    id: 'bot_cybersecurity_auditor',
    name: 'Auditor de Ciberseguridad (Alpine + Web)',
    role: BotRole.assistant,
    description:
        'Auditoría defensiva autorizada de web, Wi-Fi/LAN, PCAP, APK, secretos y privacidad local.',
    goal:
        'Auditar activos propios/autorizados con herramientas locales registradas y evidencia verificable; no ejecutar exploits ni ataques.',
    enabled: true,
    channels: const ['terminal', 'app_ui'],
    skillIds: const [
      'skill_linux',
      'skill_browser',
      'skill_browser_ai',
      'skill_document_intelligence',
      'skill_memory',
      'skill_mcp',
      'skill_security',
    ],
    permissions: const BotPermissions(
      allowLinuxExec: true,
      allowAndroidUiAutomation: false,
      allowBrowserAutomation: true,
      allowMessagingSend: false,
      allowFileSystemRead: true,
      allowFileSystemWrite: true,
      blockedTools: ['mcp.privileged', 'shizuku.exec'],
    ),
    policies: const {
      'solo_auditoria_defensiva_autorizada': 'true',
      'prohibido_exploits_o_ataques_ofensivos': 'true',
      'confirmar_comandos_activos_linux': 'true',
      'citar_evidencia_real_sin_inventar': 'true',
    },
    createdAt: now,
    updatedAt: now,
  );

  static List<BotDefinition> extra(DateTime now) => [
    BotDefinition(
      id: 'bot_web_bug_nav_auditor',
      name: 'Auditor Web, Bugs & Navegación (Linux + Browser)',
      role: BotRole.assistant,
      description:
          'Audita bugs HTML/JS, consola DevTools, enlaces rotos, TTFB/rendimiento y algoritmo de navegación/SEO usando Nano Browser y Alpine Linux.',
      goal:
          'Analizar sitios web propios o autorizados combinando bugs_web:, browser.inspect_services (DevTools), browser.audit_security y Alpine Linux (curl/dig/openssl), entregando hallazgos reales con evidencia y plan de corrección.',
      enabled: true,
      channels: const ['terminal', 'app_ui'],
      skillIds: const [
        'skill_browser',
        'skill_browser_ai',
        'skill_linux',
        'skill_document_intelligence',
        'skill_memory',
        'skill_mcp',
        'skill_security',
      ],
      permissions: const BotPermissions(
        allowLinuxExec: true,
        allowAndroidUiAutomation: false,
        allowBrowserAutomation: true,
        allowMessagingSend: false,
        allowFileSystemRead: true,
        allowFileSystemWrite: true,
        blockedTools: ['mcp.privileged', 'shizuku.exec'],
      ),
      policies: const {
        'solo_auditoria_defensiva_autorizada': 'true',
        'prohibido_exploits_o_ataques_ofensivos': 'true',
        'citar_evidencia_real_sin_inventar': 'true',
      },
      createdAt: now,
      updatedAt: now,
    ),
  ];
}
