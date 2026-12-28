// chat_bot_slash_handler.dart — Comando `/bot` para invocar agentes de Bot Studio desde el Chat.
//
// QUÉ HACE:
// Resuelve `/bots` o `/bot` (lista agentes disponibles con sus alias cortos) y
// `/bot <alias|nombre|id> <orden>` ejecutando el bot real vía [botAgentDispatcherProvider].
//
// CÓMO FUNCIONA:
// Busca coincidencias por alias (`personal`, `ventas`, `auditor`, `web`, `investigador`,
// `analista`, `documental`, `hermes`, `radar`), por ID o por nombre parcial, y despacha el
// turno con `ownerInitiated: true` y gobernanza RBAC completa.
//
// POR QUÉ EXISTE:
// Conecta Bot Studio con el Chat principal manteniendo `chat_slash_command_router.dart` < 190L.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../automation/application/bot/bot_repository.dart';
import '../../automation/application/bot/bot_session_memory_store.dart';
import '../../automation/application/bot/bot_studio_providers.dart';
import '../../automation/domain/bot/bot_definition.dart';
import '../../automation/domain/bot/bot_event.dart';

/// Enrutador del comando `/bot` desde el Chat principal hacia Bot Studio.
abstract final class ChatBotSlashHandler {
  static const Map<String, String> _aliases = {
    'personal': 'bot_personal_default',
    'emma': 'bot_personal_default',
    'ventas': 'bot_sales_default',
    'negocio': 'bot_sales_default',
    'hermes': 'bot_hermes_bridge',
    'mcp': 'bot_hermes_bridge',
    'radar': 'bot_viral_radar',
    'analista': 'bot_info_analyst',
    'documental': 'bot_document_analyst',
    'auditor': 'bot_cybersecurity_auditor',
    'seguridad': 'bot_cybersecurity_auditor',
    'investigador': 'bot_multi_ai_researcher',
    'web': 'bot_web_bug_nav_auditor',
  };

  /// Maneja `/bot` y `/bots`; devuelve `null` si el texto no corresponde a este comando.
  static Future<String?> tryHandle({required String text, required Ref ref}) async {
    final trimmed = text.trim();
    final low = trimmed.toLowerCase();
    if (low == '/bots' || low == '/bot') return _listBotsMarkdown();
    if (!low.startsWith('/bot ')) return null;

    final body = trimmed.substring(5).trim();
    final space = body.indexOf(RegExp(r'\s'));
    if (space <= 0) {
      return 'Uso: **`/bot <alias> <orden>`**\nEjemplos:\n- `/bot auditor diagnostico`\n- `/bot investigador @buscar tendencias Flutter`\n- `/bots` para ver la lista completa.';
    }
    final targetKey = body.substring(0, space).trim().toLowerCase();
    final order = body.substring(space + 1).trim();
    if (order.isEmpty) return 'Indica una orden después de `/bot $targetKey`.';

    final bots = await BotRepository.instance.listBots();
    final bot = _resolveBot(bots, targetKey);
    if (bot == null) {
      return 'No encontré un bot llamado `$targetKey`.\n\n${await _listBotsMarkdown()}';
    }
    if (!bot.enabled) {
      return 'El bot **${bot.name}** está desactivado. Actívalo en **Bot Studio** para usarlo desde el Chat.';
    }

    final event = BotEvent(
      id: 'chat_bot_${DateTime.now().millisecondsSinceEpoch}',
      type: BotEventType.message,
      channel: 'terminal',
      senderId: 'chat_owner',
      senderName: 'Dueño (Chat)',
      payload: {'text': order, 'source': 'chat_slash_bot'},
      timestamp: DateTime.now(),
    );
    final history = await BotSessionMemoryStore.historyFor(bot.id, 'chat_main');
    final res = await ref.read(botAgentDispatcherProvider).dispatch(
      bot: bot,
      event: event,
      recentHistory: history,
      ownerInitiated: true,
    );
    if (res.isSuccess && res.responseMessage.trim().isNotEmpty) {
      await BotSessionMemoryStore.appendTurn(
        botId: bot.id,
        sessionId: 'chat_main',
        userText: order,
        assistantText: res.responseMessage,
      );
    }
    final toolsLine = res.executedTools.isEmpty ? '' : '\n\n*Herramientas:* `${res.executedTools.join('`, `')}`';
    final statusIcon = res.isSuccess ? '✓' : '⚠';
    return '### ${bot.name} ($statusIcon · ${res.executionDurationMs} ms)\n${res.responseMessage.trim()}$toolsLine';
  }

  static BotDefinition? _resolveBot(List<BotDefinition> bots, String key) {
    final mappedId = _aliases[key];
    if (mappedId != null) {
      final hit = bots.where((b) => b.id == mappedId).firstOrNull;
      if (hit != null) return hit;
    }
    return bots.where((b) => b.id.toLowerCase() == key).firstOrNull ??
        bots.where((b) => b.name.toLowerCase().contains(key)).firstOrNull;
  }

  static Future<String> _listBotsMarkdown() async {
    final bots = await BotRepository.instance.listBots();
    final buf = StringBuffer('### Bots disponibles en Nano (`/bot <alias> <orden>`)\n');
    for (final b in bots) {
      final alias = _aliases.entries.where((e) => e.value == b.id).map((e) => e.key).firstOrNull ?? b.id;
      buf.writeln('- **`$alias`** → **${b.name}** (${b.enabled ? "activo" : "pausado"})');
    }
    return buf.toString().trim();
  }
}
