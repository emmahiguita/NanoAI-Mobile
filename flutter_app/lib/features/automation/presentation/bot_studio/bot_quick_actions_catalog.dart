// bot_quick_actions_catalog.dart — Catálogo de acciones rápidas contextuales para BotTestDialog.
// QUÉ HACE: Construye la lista de acciones rápidas según las skills del bot (en especial las del
//   Auditor de Ciberseguridad: TLS/Web, Profunda SPF/DMARC, TLS 1.0–1.3, SAF APK/Secretos, etc.).
// CÓMO FUNCIONA: Extrae de forma segura el dominio/URL del campo actual y arma [BotQuickAction]
//   tipados respetando las capacidades RBAC asignadas al bot.
// POR QUÉ EXISTE: Separa la definición del catálogo del widget visual (< 200L SRP).
library;

import 'package:flutter/material.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_security_drift.dart';
import '../../engine/bot/bot_web_bug_nav_tool.dart';
import '../../engine/bot/bot_security_access.dart';
import 'bot_quick_action.dart';
import 'bot_security_quick_actions.dart';

export 'bot_quick_action.dart';

/// Fábrica de acciones rápidas contextuales según el perfil del bot.
abstract final class BotQuickActionsCatalog {
  /// Extrae un dominio/URL limpio si el usuario ya escribió uno; si no, usa example.com.
  static String targetUrl(String raw) {
    final match = RegExp(
      r'https?://[^\s]+',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match != null) return match.group(0)!;
    final host = RegExp(
      r'\b([a-z0-9-]+\.[a-z]{2,})\b',
      caseSensitive: false,
    ).firstMatch(raw);
    return host != null ? 'https://${host.group(1)}' : 'https://example.com';
  }

  static String targetHost(String raw) =>
      Uri.tryParse(targetUrl(raw))?.host ?? 'example.com';

  /// Genera acciones contextuales respetando las skills reales asignadas al bot.
  static List<BotQuickAction> forBot(BotDefinition bot, String rawInput) {
    final skills = bot.skillIds.toSet();
    final url = targetUrl(rawInput);
    final host = targetHost(rawInput);

    if (BotSecurityAccess.isEnabled(bot) &&
        bot.id != 'bot_web_bug_nav_auditor') {
      return BotSecurityQuickActions.forTarget(url, host);
    }

    if (bot.id == 'bot_web_bug_nav_auditor') {
      return [
        BotQuickAction(
          label: 'Auditar Bugs/Nav',
          icon: Icons.bug_report_rounded,
          command: 'bugs_web: $url',
        ),
        const BotQuickAction(
          label: 'DevTools Consola',
          icon: Icons.developer_mode_rounded,
          command: 'devtools',
        ),
        BotQuickAction(
          label: 'TTFB / Red (Alpine)',
          icon: Icons.speed_rounded,
          command: BotWebBugNavTool.buildAlpinePerfAuditCommand(url),
        ),
        BotQuickAction(
          label: 'Enlaces Rotos (Alpine)',
          icon: Icons.link_off_rounded,
          command: BotWebBugNavTool.buildAlpineBrokenLinksCommand(url),
        ),
        BotQuickAction(
          label: 'Auditar TLS/Web',
          icon: Icons.verified_user_rounded,
          command: 'audit_web: $url',
        ),
        BotQuickAction(
          label: 'Profunda (SPF/DMARC)',
          icon: Icons.radar_rounded,
          command: BotSecurityDrift.buildDeepAlpineAuditCommand(host, url),
        ),
        BotQuickAction(
          label: 'Abrir en Browser',
          icon: Icons.open_in_browser_rounded,
          command: 'url: $url',
        ),
      ];
    }

    if (bot.id == 'bot_multi_ai_researcher') {
      return [
        const BotQuickAction(
          label: 'Ver IAs Web',
          icon: Icons.auto_awesome_rounded,
          command: 'ias:',
        ),
        const BotQuickAction(
          label: 'Preguntar (Auto)',
          icon: Icons.psychology_alt_rounded,
          command: 'ia: ',
          autoRun: false,
        ),
        const BotQuickAction(
          label: 'Gemini',
          icon: Icons.stars_rounded,
          command: 'gemini: ',
          autoRun: false,
        ),
        const BotQuickAction(
          label: 'ChatGPT',
          icon: Icons.chat_bubble_outline_rounded,
          command: 'chatgpt: ',
          autoRun: false,
        ),
        const BotQuickAction(
          label: 'Claude',
          icon: Icons.forum_outlined,
          command: 'claude: ',
          autoRun: false,
        ),
        const BotQuickAction(
          label: 'DeepSeek',
          icon: Icons.hub_outlined,
          command: 'deepseek: ',
          autoRun: false,
        ),
        const BotQuickAction(
          label: 'Buscar Web',
          icon: Icons.search_rounded,
          command: '@buscar ',
          autoRun: false,
        ),
      ];
    }

    return [
      if (skills.contains('skill_browser'))
        BotQuickAction(
          label: 'Auditar Web',
          icon: Icons.shield_outlined,
          command: 'audit_web: $url',
        ),
      if (skills.contains('skill_browser'))
        const BotQuickAction(
          label: 'Buscar Web',
          icon: Icons.search_rounded,
          command: '@buscar ',
          autoRun: false,
        ),
      if (skills.contains('skill_linux'))
        const BotQuickAction(
          label: 'Alpine OS',
          icon: Icons.terminal_rounded,
          command: 'alpine: cat /etc/os-release && uname -a',
        ),
      if (skills.contains('skill_sales_catalog')) ...const [
        BotQuickAction(label: 'Catálogo', icon: Icons.inventory_2_outlined, command: 'catalogo:'),
        BotQuickAction(label: 'Stock', icon: Icons.fact_check_outlined, command: 'stock:'),
        BotQuickAction(label: 'Agenda', icon: Icons.calendar_today_outlined, command: 'citas:'),
      ],
      if (skills.contains('skill_document_intelligence')) ...const [
        BotQuickAction(label: 'Calcular', icon: Icons.calculate_outlined, command: 'calcular: ', autoRun: false),
        BotQuickAction(label: 'Lógica', icon: Icons.rule_rounded, command: 'logica: ', autoRun: false),
      ],
      if (skills.contains('skill_mcp'))
        const BotQuickAction(label: 'Estado MCP', icon: Icons.hub_outlined, command: 'mcp: status'),
      if (skills.contains('skill_memory'))
        const BotQuickAction(label: 'Memoria', icon: Icons.bookmark_border_rounded, command: 'memoria:'),
    ];
  }
}
