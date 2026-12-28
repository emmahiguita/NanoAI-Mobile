// nano_qa_builtin_suites.dart — Catálogo de pruebas QA integradas para módulos núcleo de Nano.
//
// QUÉ HACE:
// Expone las suites deterministas integradas de [Estudio QA] para WhatsApp Web,
// Bot Studio, MCP y Skills, y Búho AI sin requerir grabaciones previas ni
// depender exclusivamente de accesibilidad externa.
//
// CÓMO FUNCIONA:
// Define el catálogo inmutable [all], identifica suites reservadas mediante
// [isBuiltin] y las fusiona en [mergeWithSaved] junto con los scripts del usuario
// manteniendo orden estable y cero duplicados por nombre.
//
// POR QUÉ EXISTE:
// Garantiza que las pruebas QA de los módulos críticos aparezcan siempre listas
// para inspeccionar y ejecutar en Android e iOS (< 140 líneas).
library;

import 'nano_qa_step_runner.dart';
import 'nano_qa_suite_store.dart';

abstract final class NanoQaBuiltinSuites {
  static const whatsappWebName = 'QA · WhatsApp Web';
  static const botStudioName = 'QA · Bot Studio';
  static const mcpSkillsName = 'QA · MCP y Skills';
  static const buhoAiName = 'QA · Búho AI';

  static const Set<String> _builtinNames = {
    whatsappWebName,
    botStudioName,
    mcpSkillsName,
    buhoAiName,
  };

  /// Indica si [suiteName] pertenece al catálogo interno ejecutable en vivo.
  static bool isBuiltin(String suiteName) => _builtinNames.contains(suiteName);

  /// Devuelve todas las suites integradas listas para Estudio QA.
  static List<NanoQaSavedSuite> get all => const [
    NanoQaSavedSuite(
      suiteName: whatsappWebName,
      updatedAtIso: '',
      steps: [
        NanoQaStep(
          action: NanoQaAction.snapshot,
          target: 'whatsapp_web_bridge',
          description: 'Verificar controlador de sesión y dominio permitido',
        ),
        NanoQaStep(
          action: NanoQaAction.openUrl,
          target: 'https://web.whatsapp.com',
          description: 'Abrir WhatsApp Web y confirmar titularidad foreground',
        ),
        NanoQaStep(
          action: NanoQaAction.back,
          target: 'whatsapp_web_release',
          description: 'Cerrar ruta WhatsApp Web y liberar titularidad',
        ),
      ],
    ),
    NanoQaSavedSuite(
      suiteName: botStudioName,
      updatedAtIso: '',
      steps: [
        NanoQaStep(
          action: NanoQaAction.snapshot,
          target: 'bots_catalog',
          description: 'Comprobar catálogo de skills y lista reactiva de bots',
        ),
        NanoQaStep(
          action: NanoQaAction.waitForVisible,
          target: 'Bot Studio',
          description: 'Navegar a /automation/bot-studio y verificar montaje',
        ),
        NanoQaStep(
          action: NanoQaAction.back,
          target: 'bot_studio_exit',
          description: 'Retornar limpio desde Bot Studio hacia Estudio QA',
        ),
      ],
    ),
    NanoQaSavedSuite(
      suiteName: mcpSkillsName,
      updatedAtIso: '',
      steps: [
        NanoQaStep(
          action: NanoQaAction.snapshot,
          target: 'mcp_registry',
          description: 'Validar registro MCP, catálogo de herramientas y journal',
        ),
        NanoQaStep(
          action: NanoQaAction.waitForVisible,
          target: 'Skills y MCP',
          description: 'Navegar a /automation/skills-mcp y verificar montaje',
        ),
        NanoQaStep(
          action: NanoQaAction.back,
          target: 'mcp_exit',
          description: 'Retornar limpio desde Skills y MCP hacia Estudio QA',
        ),
      ],
    ),
    NanoQaSavedSuite(
      suiteName: buhoAiName,
      updatedAtIso: '',
      steps: [
        NanoQaStep(
          action: NanoQaAction.snapshot,
          target: 'buho_controller',
          description: 'Comprobar controlador y sesión compartida de Búho AI',
        ),
        NanoQaStep(
          action: NanoQaAction.waitForVisible,
          target: 'Búho AI',
          description: 'Expandir panel flotante de Búho AI y verificar estado visible',
        ),
        NanoQaStep(
          action: NanoQaAction.back,
          target: 'buho_hide',
          description: 'Alternar modo del Búho AI y ocultar panel limpiamente',
        ),
      ],
    ),
  ];

  /// Fusiona scripts de usuario con las suites integradas evitando duplicados por nombre.
  static List<NanoQaSavedSuite> mergeWithSaved(List<NanoQaSavedSuite> saved) {
    final byName = <String, NanoQaSavedSuite>{
      for (final s in saved) s.suiteName: s,
    };
    final out = <NanoQaSavedSuite>[
      for (final b in all) byName.remove(b.suiteName) ?? b,
      ...byName.values,
    ];
    return List<NanoQaSavedSuite>.unmodifiable(out);
  }
}
