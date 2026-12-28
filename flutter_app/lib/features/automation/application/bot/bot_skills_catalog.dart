/// BOT-SKILLS-CATALOG-01 — Catálogo Oficial de Habilidades para Nano Bot Runtime.
///
/// **QUÉ HACE:**
/// Provee el registro estandarizado de habilidades que cualquier bot puede incorporar,
/// asociando cada skill con las herramientas ejecutables reales del sistema.
///
/// **CÓMO FUNCIONA:**
/// Diccionario inmutable de BotSkill categorizadas con íconos, requerimientos de privilegio
/// y conjuntos de herramientas (tools) validadas por el AgentToolDispatcher.
///
/// **POR QUÉ:**
/// Elimina la necesidad de programar lógica desde cero para cada bot nuevo: basta con
/// seleccionar las skills deseadas para dotar al agente de capacidades operativas inmediatas.
library;

import '../../domain/bot/bot_role.dart';
import '../../domain/bot/bot_skill.dart';
import 'bot_builtin_skills.dart';
import 'bot_security_skill.dart';

final class BotSkillsCatalog {
  BotSkillsCatalog._();

  static const skillLinux = nanoSkillLinux;
  static const skillBrowser = nanoSkillBrowser;
  static const skillWhatsApp = nanoSkillWhatsApp;
  static const skillTelegram = nanoSkillTelegram;
  static const skillAndroidUi = nanoSkillAndroidUi;
  static const skillCatalog = nanoSkillCatalog;
  static const skillPersonalMemory = nanoSkillPersonalMemory;
  static const skillCalendar = nanoSkillCalendar;
  static const skillBrowserAi = nanoSkillBrowserAi;
  static const skillMcp = nanoSkillMcp;
  static const skillDocumentIntelligence = nanoSkillDocumentIntelligence;

  static const List<BotSkill> allSkills = [
    skillWhatsApp,
    skillTelegram,
    skillPersonalMemory,
    skillDocumentIntelligence,
    skillBrowserAi,
    skillMcp,
    skillLinux,
    skillBrowser,
    skillCatalog,
    skillCalendar,
    skillAndroidUi,
    nanoSecuritySkill,
  ];

  static BotSkill? getSkill(String id) {
    for (final s in allSkills) {
      if (s.id == id) return s;
    }
    return null;
  }

  static List<String> defaultSkillsForRole(BotRole role) {
    switch (role) {
      case BotRole.personal:
        return [
          skillWhatsApp.id,
          skillPersonalMemory.id,
          skillLinux.id,
          skillBrowser.id,
        ];
      case BotRole.sales:
        return [skillWhatsApp.id, skillCatalog.id, skillCalendar.id];
      case BotRole.support:
        return [skillWhatsApp.id, skillBrowser.id, skillAndroidUi.id];
      case BotRole.assistant:
        return [
          skillWhatsApp.id,
          skillLinux.id,
          skillCalendar.id,
          skillBrowser.id,
        ];
      case BotRole.security:
        return [skillLinux.id, skillBrowser.id, 'skill_security'];
      case BotRole.custom:
        return [skillWhatsApp.id];
    }
  }
}
