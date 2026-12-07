// browser_history_notifier.dart — Estado reactivo y persistente de historial y marcadores web.
//
// QUÉ HACE:
// Gestiona las páginas visitadas (sin incluir perfiles aislados/privados) y los
// marcadores favoritos de Nano Browser con persistencia real entre reinicios.
//
// CÓMO FUNCIONA:
// Hidrata de forma asíncrona desde `SharedPreferences` mediante [_BrowserHistoryStorage],
// fusionando visitas o cambios tempranos y persistiendo cada mutación al instante.
//
// POR QUÉ EXISTE:
// Garantiza que los favoritos e historial del usuario sobrevivan cierres de la app (< 150 líneas, SRP).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'browser_history_storage.dart';

class BrowserHistoryItem {
  final String url;
  final String title;
  final DateTime visitedAt;

  const BrowserHistoryItem({
    required this.url,
    required this.title,
    required this.visitedAt,
  });
}

class BrowserBookmarkItem {
  final String url;
  final String title;
  final DateTime? addedAt;

  const BrowserBookmarkItem({
    required this.url,
    required this.title,
    this.addedAt,
  });
}

class BrowserHistoryState {
  static const List<BrowserBookmarkItem> defaultBookmarks = [
    BrowserBookmarkItem(url: 'https://www.google.com', title: 'Google'),
    BrowserBookmarkItem(url: 'https://m.youtube.com', title: 'YouTube'),
    BrowserBookmarkItem(url: 'https://github.com', title: 'GitHub'),
    BrowserBookmarkItem(url: 'https://en.wikipedia.org', title: 'Wikipedia'),
  ];

  final List<BrowserHistoryItem> history;
  final List<BrowserBookmarkItem> bookmarks;

  const BrowserHistoryState({
    this.history = const [],
    this.bookmarks = defaultBookmarks,
  });

  bool isBookmarked(String url) => bookmarks.any((b) => b.url == url);

  BrowserHistoryState copyWith({
    List<BrowserHistoryItem>? history,
    List<BrowserBookmarkItem>? bookmarks,
  }) {
    return BrowserHistoryState(
      history: history ?? this.history,
      bookmarks: bookmarks ?? this.bookmarks,
    );
  }
}

class BrowserHistoryNotifier extends StateNotifier<BrowserHistoryState> {
  BrowserHistoryNotifier({bool persist = true})
      : _persist = persist,
        super(const BrowserHistoryState(history: [])) {
    if (_persist) {
      _prefs = SharedPreferences.getInstance();
      unawaited(_hydrate());
    }
  }

  final bool _persist;
  Future<SharedPreferences>? _prefs;
  bool _hydrated = false;
  bool _historyDirtyBeforeLoad = false;
  bool _historyClearedBeforeLoad = false;
  bool _bookmarksEditedBeforeLoad = false;

  Future<void> _hydrate() async {
    try {
      final prefs = await _prefs!;
      if (!mounted) return;
      final restored = _BrowserHistoryStorage.restore(
        prefs,
        inFlightHistory: _historyClearedBeforeLoad ? const [] : state.history,
        overriddenBookmarks: _bookmarksEditedBeforeLoad ? state.bookmarks : null,
      );
      _hydrated = true;
      state = _historyClearedBeforeLoad
          ? restored.copyWith(history: state.history)
          : restored;
      // Persiste mutaciones tempranas ya fusionadas sin sobrescribir datos previos en disco.
      if (_historyDirtyBeforeLoad || _historyClearedBeforeLoad) {
        unawaited(_BrowserHistoryStorage.writeHistory(_prefs!, state.history));
      }
      if (_bookmarksEditedBeforeLoad) {
        unawaited(_BrowserHistoryStorage.writeBookmarks(_prefs!, state.bookmarks));
      }
    } catch (_) {
      _hydrated = true;
    }
  }

  void recordVisit(String url, String title) {
    if (url.isEmpty || url.startsWith('about:')) return;
    final item = BrowserHistoryItem(
      url: url,
      title: title.isNotEmpty ? title : url,
      visitedAt: DateTime.now(),
    );
    final filtered = state.history.where((h) => h.url != url).toList();
    final updated = [item, ...filtered].take(_BrowserHistoryStorage.maxHistoryItems).toList();
    state = state.copyWith(history: updated);
    if (!_hydrated) {
      _historyDirtyBeforeLoad = true;
      return;
    }
    if (_persist && _prefs != null) {
      unawaited(_BrowserHistoryStorage.writeHistory(_prefs!, updated));
    }
  }

  void clearHistory() {
    if (!_hydrated) {
      _historyClearedBeforeLoad = true;
      state = state.copyWith(history: const []);
      return;
    }
    state = state.copyWith(history: const []);
    if (_persist && _prefs != null) {
      unawaited(_BrowserHistoryStorage.writeHistory(_prefs!, const []));
    }
  }

  void toggleBookmark(String url, String title) {
    if (url.isEmpty) return;
    final List<BrowserBookmarkItem> updated;
    if (state.isBookmarked(url)) {
      updated = state.bookmarks.where((b) => b.url != url).toList();
    } else {
      updated = [
        ...state.bookmarks,
        BrowserBookmarkItem(
          url: url,
          title: title.isNotEmpty ? title : url,
          addedAt: DateTime.now(),
        ),
      ];
    }
    state = state.copyWith(bookmarks: updated);
    if (!_hydrated) {
      _bookmarksEditedBeforeLoad = true;
      return;
    }
    if (_persist && _prefs != null) {
      unawaited(_BrowserHistoryStorage.writeBookmarks(_prefs!, updated));
    }
  }

  void removeBookmark(String url) {
    final updated = state.bookmarks.where((b) => b.url != url).toList();
    state = state.copyWith(bookmarks: updated);
    if (!_hydrated) {
      _bookmarksEditedBeforeLoad = true;
      return;
    }
    if (_persist && _prefs != null) {
      unawaited(_BrowserHistoryStorage.writeBookmarks(_prefs!, updated));
    }
  }
}

final browserHistoryProvider =
    StateNotifierProvider<BrowserHistoryNotifier, BrowserHistoryState>((ref) {
      return BrowserHistoryNotifier();
    });
