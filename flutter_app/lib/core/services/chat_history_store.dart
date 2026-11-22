import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_models.dart';

/// Persistencia serializada del historial de Chat.
///
/// Fuente de verdad: archivo `chat_history.json` escrito con
/// `writeAsStringSync(flush: true)` — la escritura síncrona con flush real
/// sobrevive al SIGKILL de ColorOS (BFGS por presión de memoria), donde el
/// apply() async de SharedPreferences perdía la última respuesta generada.
/// SharedPreferences queda solo como legado de lectura (migración).
class ChatHistoryStore {
  static const String _legacyPrefsKey = 'nanoai_chat_history';
  static const String _fileName = 'chat_history.json';
  static const String _archiveFileName = 'chat_archive.json';

  File _file;

  ChatHistoryStore() : _file = File('chat_history.json');

  /// Resuelve el archivo real la primera vez (necesita contexto de directorio).
  Future<void> _ensureFile() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/$_fileName');
  }

  Future<File> _archiveFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_archiveFileName');
  }

  Future<List<ChatMessage>> restore() async {
    try {
      await _ensureFile();
      if (await _file.exists()) {
        final raw = await _file.readAsString();
        return _decode(raw);
      }
      // Migración: historial previo guardado en SharedPreferences.
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_legacyPrefsKey);
      if (legacy != null && legacy.isNotEmpty) {
        return _decode(legacy);
      }
      return const [];
    } catch (error) {
      debugPrint('[chat_history] Historial no disponible: $error');
      return const [];
    }
  }

  List<ChatMessage> _decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    final messages = <ChatMessage>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      try {
        messages.add(ChatMessage.fromJson(Map<String, dynamic>.from(entry)));
      } catch (error) {
        debugPrint('[chat_history] Entrada inválida ignorada: $error');
      }
    }
    return messages;
  }

  /// Guardado SÍNCRONO con flush: el dato llega a disco antes de devolver.
  /// 2 KB de JSON cuestan ~5 ms — costo trivial frente a perder la última
  /// respuesta por un kill del sistema.
  Future<void> save(List<ChatMessage> messages) async {
    try {
      await _ensureFile();
      final snapshot = jsonEncode(
        messages.map((message) => message.toJson()).toList(),
      );
      _file.writeAsStringSync(snapshot, flush: true);
    } catch (error) {
      debugPrint('[chat_history] Error de persistencia: $error');
    }
  }

  Future<void> clear() async {
    try {
      await _ensureFile();
      if (await _file.exists()) {
        await _file.delete();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyPrefsKey);
    } catch (error) {
      debugPrint('[chat_history] Error de persistencia: $error');
    }
  }

  /// Archiva una conversación terminada para listarla y restaurarla desde el Drawer.
  Future<void> archiveConversation(List<ChatMessage> messages) async {
    if (messages.isEmpty) return;
    try {
      final file = await _archiveFile();
      final existing = await restoreArchive();
      final firstUser = messages.firstWhere(
        (m) => m.sender == MessageSender.user,
        orElse: () => messages.first,
      );
      final entry = <String, dynamic>{
        'id': '${firstUser.id}_${messages.length}',
        'title': firstUser.text.trim().isNotEmpty
            ? firstUser.text.trim()
            : 'Conversación (${messages.length})',
        'savedAt': DateTime.now().toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };
      final filtered = existing.where((e) => e['id'] != entry['id']).toList();
      final next = [entry, ...filtered].take(30).toList();
      file.writeAsStringSync(jsonEncode(next), flush: true);
    } catch (error) {
      debugPrint('[chat_history] Error al archivar: $error');
    }
  }

  Future<List<Map<String, dynamic>>> restoreArchive() async {
    try {
      final file = await _archiveFile();
      if (!await file.exists()) return const [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    } catch (error) {
      debugPrint('[chat_history] Error leyendo archivo: $error');
      return const [];
    }
  }

  Future<void> clearArchive() async {
    try {
      final file = await _archiveFile();
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('[chat_history] Error limpiando archivo: $error');
    }
  }
}
