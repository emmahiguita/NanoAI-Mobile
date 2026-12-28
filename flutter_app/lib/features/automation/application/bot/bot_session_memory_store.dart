// bot_session_memory_store.dart — Memoria conversacional persistente por `(botId, sessionId)`.
//
// QUÉ HACE:
// Conserva hasta 10 turnos recientes por cada par `(botId, sessionId)` (Bot Studio, Chat `/bot`
// y Telegram Bot API) en `SharedPreferences` (`nano_bot_sessions_v1`, tope 20 sesiones LRU)
// para que cada bot recuerde el hilo tras reiniciar la app sin mezclar memorias entre agentes.
//
// CÓMO FUNCIONA:
// Hidrata una sola vez, recorta cada mensaje a 480 caracteres, omite comandos de credenciales
// sensibles y expulsa la sesión más antigua al superar el límite LRU.
//
// POR QUÉ EXISTE:
// Aplica el patrón de sesiones aisladas por agente de OpenAI Agents / Nanobot sin BD pesada (< 120L).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Almacén persistente acotado de memoria conversacional aislada por bot y chat.
abstract final class BotSessionMemoryStore {
  static const _storageKey = 'nano_bot_sessions_v1';
  static const int _maxTurnsPerSession = 10;
  static const int _maxSessions = 20;
  static const int _maxCharsPerMsg = 480;

  static final Map<String, List<Map<String, String>>> _sessions = {};
  static bool _loaded = false;

  static String _key(String botId, String sessionId) => '${botId.trim()}::${sessionId.trim()}';

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        if (entry.value is! List) continue;
        final turns = <Map<String, String>>[];
        for (final item in (entry.value as List)) {
          if (item is! Map) continue;
          final role = (item['role'] ?? 'user').toString();
          final content = (item['content'] ?? '').toString().trim();
          if (content.isNotEmpty) turns.add({'role': role, 'content': content});
        }
        if (turns.isNotEmpty) _sessions[entry.key.toString()] = turns;
      }
    } catch (_) {}
  }

  /// Devuelve el historial reciente aislado para `(botId, sessionId)`.
  static Future<List<Map<String, String>>> historyFor(String botId, String sessionId) async {
    await ensureLoaded();
    final list = _sessions[_key(botId, sessionId)];
    return list == null ? const [] : List<Map<String, String>>.unmodifiable(list);
  }

  /// Agrega un par `(usuario, asistente)` acotado y persiste en disco.
  static Future<void> appendTurn({
    required String botId,
    required String sessionId,
    required String userText,
    required String assistantText,
  }) async {
    final u = userText.trim();
    final a = assistantText.trim();
    if (u.isEmpty || a.isEmpty) return;
    final low = u.toLowerCase();
    if (low.startsWith('clave:') || low.startsWith('genclave') || low.startsWith('osv:')) return;

    await ensureLoaded();
    final k = _key(botId, sessionId);
    final list = _sessions.remove(k) ?? <Map<String, String>>[];
    list.add({'role': 'user', 'content': _clip(u)});
    list.add({'role': 'assistant', 'content': _clip(a)});
    while (list.length > _maxTurnsPerSession * 2) {
      list.removeAt(0);
    }
    _sessions[k] = list;
    while (_sessions.length > _maxSessions) {
      _sessions.remove(_sessions.keys.first);
    }
    await _persist();
  }

  /// Borra la memoria de una sesión concreta de un bot.
  static Future<void> clearSession(String botId, String sessionId) async {
    await ensureLoaded();
    if (_sessions.remove(_key(botId, sessionId)) != null) {
      await _persist();
    }
  }

  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_sessions));
    } catch (_) {}
  }

  static String _clip(String text) =>
      text.length <= _maxCharsPerMsg ? text : '${text.substring(0, _maxCharsPerMsg - 1)}…';
}
