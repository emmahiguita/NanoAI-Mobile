part of 'browser_history_notifier.dart';

// browser_history_storage.dart — Persistencia en SharedPreferences para historial y marcadores.
//
// QUÉ HACE:
// Serializa y restaura en disco el historial de navegación (hasta 200 entradas)
// y la lista de marcadores favoritos del usuario (`nano_browser_history_v1` y
// `nano_browser_bookmarks_v1`).
//
// CÓMO FUNCIONA:
// Guarda JSON compacto en `SharedPreferences` y fusiona mutaciones ocurridas en memoria
// antes de que termine la lectura asíncrona inicial para no perder clics tempranos.
//
// POR QUÉ EXISTE:
// Evita que los favoritos y páginas visitadas desaparezcan al cerrar NanoAI (< 130 líneas, SRP).
abstract final class _BrowserHistoryStorage {
  static const historyKey = 'nano_browser_history_v1';
  static const bookmarksKey = 'nano_browser_bookmarks_v1';
  static const maxHistoryItems = 200;

  static BrowserHistoryState restore(
    SharedPreferences prefs, {
    required List<BrowserHistoryItem> inFlightHistory,
    required List<BrowserBookmarkItem>? overriddenBookmarks,
  }) {
    final savedHistory = _decodeHistory(prefs.getString(historyKey));
    final seenUrls = <String>{};
    final mergedHistory = <BrowserHistoryItem>[];
    for (final item in [...inFlightHistory, ...savedHistory]) {
      if (item.url.isNotEmpty && seenUrls.add(item.url)) {
        mergedHistory.add(item);
        if (mergedHistory.length >= maxHistoryItems) break;
      }
    }

    final List<BrowserBookmarkItem> bookmarks;
    if (overriddenBookmarks != null) {
      bookmarks = overriddenBookmarks;
    } else if (prefs.containsKey(bookmarksKey)) {
      bookmarks = _decodeBookmarks(prefs.getString(bookmarksKey));
    } else {
      bookmarks = BrowserHistoryState.defaultBookmarks;
    }

    return BrowserHistoryState(history: mergedHistory, bookmarks: bookmarks);
  }

  static Future<void> writeHistory(
    Future<SharedPreferences> prefsFuture,
    List<BrowserHistoryItem> items,
  ) async {
    final prefs = await prefsFuture;
    final payload = [
      for (final h in items.take(maxHistoryItems))
        {
          'url': h.url,
          'title': h.title,
          'visitedAt': h.visitedAt.toIso8601String(),
        },
    ];
    await prefs.setString(historyKey, jsonEncode(payload));
  }

  static Future<void> writeBookmarks(
    Future<SharedPreferences> prefsFuture,
    List<BrowserBookmarkItem> items,
  ) async {
    final prefs = await prefsFuture;
    final payload = [
      for (final b in items)
        {
          'url': b.url,
          'title': b.title,
          if (b.addedAt != null) 'addedAt': b.addedAt!.toIso8601String(),
        },
    ];
    await prefs.setString(bookmarksKey, jsonEncode(payload));
  }

  static List<BrowserHistoryItem> _decodeHistory(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final m in list.whereType<Map>())
          if ((m['url'] ?? '').toString().isNotEmpty)
            BrowserHistoryItem(
              url: m['url'].toString(),
              title: (m['title'] ?? m['url']).toString(),
              visitedAt:
                  DateTime.tryParse((m['visitedAt'] ?? '').toString()) ??
                  DateTime.fromMillisecondsSinceEpoch(0),
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static List<BrowserBookmarkItem> _decodeBookmarks(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final m in list.whereType<Map>())
          if ((m['url'] ?? '').toString().isNotEmpty)
            BrowserBookmarkItem(
              url: m['url'].toString(),
              title: (m['title'] ?? m['url']).toString(),
              addedAt: DateTime.tryParse((m['addedAt'] ?? '').toString()),
            ),
      ];
    } catch (_) {
      return BrowserHistoryState.defaultBookmarks;
    }
  }
}
