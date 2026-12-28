// browser_music_history_store.dart — Historial persistente ultraligero de canciones YouTube reproducidas.
//
// QUÉ HACE:
// Registra automáticamente cada canción reproducida por [BrowserAudioHandler] (título,
// artista, `videoId` y fecha) en un JSON compacto (< 20 KB, máximo 80 pistas) dentro de
// `SharedPreferences`, sin almacenar archivos multimedia ni aumentar el peso del APK.
//
// CÓMO FUNCIONA:
// Extrae el `videoId` de 11 caracteres desde `data['url']`, `data['mediaId']` o `data['artwork']`
// (`/vi/<id>/`), deduplica por `videoId` manteniendo la más reciente arriba y notifica a la UI
// mediante [entries] (`ValueNotifier`).
//
// POR QUÉ EXISTE:
// Garantiza que la pestaña "Música" siempre muestre canciones reales incluso cuando YouTube
// navega internamente sin disparar eventos de historial de WebView (< 145 líneas, SRP).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Entrada inmutable de una canción reproducida en YouTube.
final class BrowserMusicHistoryEntry {
  const BrowserMusicHistoryEntry({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.url,
    required this.playedAtMs,
  });

  final String videoId;
  final String title;
  final String artist;
  final String url;
  final int playedAtMs;

  String get thumbnailUrl => 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';

  Map<String, dynamic> toJson() => {
    'v': videoId,
    't': title,
    'a': artist,
    'u': url,
    'ts': playedAtMs,
  };

  static BrowserMusicHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final v = (raw['v'] ?? '').toString().trim();
    if (v.length < 8) return null;
    return BrowserMusicHistoryEntry(
      videoId: v,
      title: (raw['t'] ?? '').toString().trim(),
      artist: (raw['a'] ?? '').toString().trim(),
      url: (raw['u'] ?? 'https://m.youtube.com/watch?v=$v').toString(),
      playedAtMs: (raw['ts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Almacén reactivo global del historial musical de Nano Browser.
abstract final class BrowserMusicHistoryStore {
  static const _prefsKey = 'nano_browser_yt_music_history_v1';
  static const _maxEntries = 80;
  static final RegExp _ytIdRe = RegExp(r'(?:[?&]v=|youtu\.be\/|\/vi\/)([A-Za-z0-9_-]{11})');
  static final RegExp _bareIdRe = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static final ValueNotifier<List<BrowserMusicHistoryEntry>> entries =
      ValueNotifier<List<BrowserMusicHistoryEntry>>(const []);

  static bool _loaded = false;
  static String _lastRecordedKey = '';

  /// Hidrata el historial guardado en disco una sola vez de forma asíncrona.
  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      final restored = list
          .map(BrowserMusicHistoryEntry.fromJson)
          .whereType<BrowserMusicHistoryEntry>()
          .toList(growable: false);
      if (restored.isNotEmpty) {
        final merged = _merge(entries.value, restored);
        entries.value = merged;
      }
    } catch (_) {}
  }

  /// Registra una canción desde el payload en vivo de [BrowserAudioHandler].
  static void recordFromAudioPayload(Map data) {
    final vid = _extractVideoId(data);
    if (vid == null) return;
    final rawTitle = (data['title'] ?? '').toString().trim();
    final title = rawTitle
        .replaceAll(RegExp(r'\s*-\s*YouTube(\s+Music)?$', caseSensitive: false), '')
        .trim();
    final artist = (data['artist'] ?? '').toString().trim();
    final safeTitle = title.isNotEmpty ? title : 'Canción ($vid)';
    final dedupeKey = '$vid|$safeTitle|$artist';
    if (dedupeKey == _lastRecordedKey) return;
    _lastRecordedKey = dedupeKey;

    final next = BrowserMusicHistoryEntry(
      videoId: vid,
      title: safeTitle,
      artist: artist,
      url: 'https://m.youtube.com/watch?v=$vid',
      playedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final updated = _merge([next], entries.value);
    entries.value = updated;
    unawaited(_persist(updated));
  }

  /// Elimina una canción individual del historial musical y persiste el cambio.
  static Future<void> removeByVideoId(String videoId) async {
    final next = entries.value.where((e) => e.videoId != videoId).toList(growable: false);
    if (next.length == entries.value.length) return;
    _lastRecordedKey = '';
    entries.value = next;
    await _persist(next);
  }

  /// Reordena la cola del historial musical (`onReorderItem` ya entrega el índice destino ajustado).
  static Future<void> reorder(int oldIndex, int newIndex) async {
    final list = List<BrowserMusicHistoryEntry>.of(entries.value);
    if (oldIndex < 0 || oldIndex >= list.length) return;
    final target = newIndex.clamp(0, list.length - 1);
    if (target == oldIndex) return;
    final moved = list.removeAt(oldIndex);
    list.insert(target, moved);
    entries.value = List<BrowserMusicHistoryEntry>.unmodifiable(list);
    await _persist(list);
  }

  /// Borra todas las canciones guardadas en el historial musical.
  static Future<void> clear() async {
    _lastRecordedKey = '';
    entries.value = const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }

  static String? _extractVideoId(Map data) {
    for (final key in const ['url', 'artwork', 'mediaId']) {
      final raw = (data[key] ?? '').toString().trim();
      if (raw.isEmpty) continue;
      final match = _ytIdRe.firstMatch(raw);
      if (match != null) return match.group(1);
      if (key == 'mediaId' && _bareIdRe.hasMatch(raw)) return raw;
    }
    return null;
  }

  static List<BrowserMusicHistoryEntry> _merge(
    List<BrowserMusicHistoryEntry> primary,
    List<BrowserMusicHistoryEntry> secondary,
  ) {
    final seen = <String>{};
    final out = <BrowserMusicHistoryEntry>[];
    for (final item in [...primary, ...secondary]) {
      if (seen.add(item.videoId)) out.add(item);
      if (out.length >= _maxEntries) break;
    }
    return out;
  }

  static Future<void> _persist(List<BrowserMusicHistoryEntry> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final e in list) e.toJson()]),
      );
    } catch (_) {}
  }
}
