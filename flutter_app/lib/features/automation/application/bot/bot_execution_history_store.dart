// bot_execution_history_store.dart — Historial y métricas persistentes de ejecuciones por bot.
//
// QUÉ HACE:
// Registra cada ejecución de [BotAgentDispatcher] (bot, canal, resumen del pedido, éxito/error,
// herramientas invocadas, latencia en ms y fecha) en `SharedPreferences` (búfer circular de 40
// entradas) para inspeccionar desempeño real en Bot Studio.
//
// CÓMO FUNCIONA:
// Hidrata una sola vez desde `nano_bot_exec_history_v1`, omite comandos sensibles de credenciales,
// notifica cambios vía [revision] y expone métricas agregadas por `botId`.
//
// POR QUÉ EXISTE:
// Evita que las pruebas y ejecuciones se pierdan al cerrar el modal o la app (< 155L, SRP).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';

/// Registro inmutable de una ejecución real de un bot.
final class BotExecutionRecord {
  const BotExecutionRecord({
    required this.botId,
    required this.botName,
    required this.channel,
    required this.promptPreview,
    required this.isSuccess,
    required this.durationMs,
    required this.tools,
    required this.summary,
    required this.timestampMs,
  });

  final String botId;
  final String botName;
  final String channel;
  final String promptPreview;
  final bool isSuccess;
  final int durationMs;
  final List<String> tools;
  final String summary;
  final int timestampMs;

  Map<String, Object?> toMap() => {
    'botId': botId,
    'botName': botName,
    'ch': channel,
    'prompt': promptPreview,
    'ok': isSuccess,
    'ms': durationMs,
    'tools': tools,
    'sum': summary,
    'ts': timestampMs,
  };

  factory BotExecutionRecord.fromMap(Map<dynamic, dynamic> m) => BotExecutionRecord(
    botId: (m['botId'] ?? '').toString(),
    botName: (m['botName'] ?? '').toString(),
    channel: (m['ch'] ?? '').toString(),
    promptPreview: (m['prompt'] ?? '').toString(),
    isSuccess: m['ok'] == true,
    durationMs: (m['ms'] as num?)?.toInt() ?? 0,
    tools: (m['tools'] as List? ?? const []).map((e) => '$e').toList(growable: false),
    summary: (m['sum'] ?? '').toString(),
    timestampMs: (m['ts'] as num?)?.toInt() ?? 0,
  );
}

/// Métricas agregadas de un bot sobre su historial reciente.
typedef BotExecutionStats = ({int total, int okCount, int avgMs});

/// Almacén singleton reactivo de ejecuciones reales de bots.
abstract final class BotExecutionHistoryStore {
  static const _storageKey = 'nano_bot_exec_history_v1';
  static const int _maxEntries = 40;

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static List<BotExecutionRecord> _entries = const [];
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      _entries = list.whereType<Map>().map(BotExecutionRecord.fromMap).toList(growable: false);
      revision.value++;
    } catch (_) {}
  }

  static List<BotExecutionRecord> entriesForBot(String botId) =>
      _entries.where((e) => e.botId == botId).toList(growable: false);

  static BotExecutionStats statsForBot(String botId) {
    final list = entriesForBot(botId);
    if (list.isEmpty) return (total: 0, okCount: 0, avgMs: 0);
    final ok = list.where((e) => e.isSuccess).length;
    final avg = list.fold<int>(0, (s, e) => s + e.durationMs) ~/ list.length;
    return (total: list.length, okCount: ok, avgMs: avg);
  }

  /// Registra el resultado de un turno salvo entradas de credenciales sensibles.
  static Future<void> record({
    required BotDefinition bot,
    required BotEvent event,
    required BotExecutionResult result,
  }) async {
    final rawText = event.textContent.trim();
    final low = rawText.toLowerCase();
    if (low.startsWith('clave:') || low.startsWith('genclave') || BotLocalCredentials.isSensitive(result)) {
      return;
    }
    await ensureLoaded();
    final record = BotExecutionRecord(
      botId: bot.id,
      botName: bot.name,
      channel: event.channel.isEmpty ? 'app_ui' : event.channel,
      promptPreview: _clip(rawText, 90),
      isSuccess: result.isSuccess,
      durationMs: result.executionDurationMs,
      tools: result.executedTools.take(6).toList(growable: false),
      summary: _clip(result.responseMessage.replaceAll(RegExp(r'\s+'), ' '), 130),
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
    _entries = [record, ..._entries].take(_maxEntries).toList(growable: false);
    revision.value++;
    await _persist();
  }

  static Future<void> clearBot(String botId) async {
    await ensureLoaded();
    _entries = _entries.where((e) => e.botId != botId).toList(growable: false);
    revision.value++;
    await _persist();
  }

  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode([for (final e in _entries) e.toMap()]));
    } catch (_) {}
  }

  static String _clip(String text, int limit) =>
      text.length <= limit ? text : '${text.substring(0, limit - 1)}…';
}
