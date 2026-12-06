// browser_music_discovery.dart — Motor adaptativo `musicaTE` v3 de descubrimiento variado afín al gusto.
//
// QUÉ HACE:
// Orquesta exploraciones musicales en YouTube combinando la pista activa, el perfil aprendido
// en el navegador (`learnedTokens` y `learnedAuthors`) y un grafo multigénero de 28 estilos sin
// caer en bucles repetitivos ni imponer un único género por defecto.
//
// CÓMO FUNCIONA:
// - Delega en `browser_music_taste_ring.part.dart` las búsquedas personalizadas de anillo de gusto.
// - Cuando navega por el grafo de géneros, alterna 72 % vecindad acústica (`neighbors`) y 28 %
//   exploración fresca excluyendo etiquetas (`_tagWindow = 8`) y consultas (`_queryWindow = 24`).
//
// POR QUÉ EXISTE:
// Ofrece variedad real alineada a los gustos individuales de cada usuario en YouTube (< 199 líneas).
library;

import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'browser_music_affinity_bandit.dart';

part 'browser_music_catalog.part.dart';
part 'browser_music_catalog_urban.part.dart';
part 'browser_music_catalog_global.part.dart';
part 'browser_music_taste_ring.part.dart';

class BrowserMusicPick {
  const BrowserMusicPick({
    required this.label,
    required this.url,
    required this.tag,
    this.query = '',
  });

  final String label;
  final String url;
  final String tag;
  final String query;
}

class BrowserMusicDiscovery {
  BrowserMusicDiscovery._();

  static const String _tagsKey = 'nano_music_recent_tags_v2';
  static const String _queriesKey = 'nano_music_recent_queries_v2';
  static const int _tagWindow = 8;
  static const int _queryWindow = 24;

  static final Random _rng = Random();
  static final List<String> _recentTags = <String>[];
  static final List<String> _recentQueries = <String>[];
  static final Map<String, RegExp> _keywordRegexCache = <String, RegExp>{};
  static bool _hydrated = false;

  /// Hidrata el historial reciente desde almacenamiento local de forma idempotente.
  static Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    unawaited(BrowserMusicAffinityBandit.instance.hydrate());
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTags = prefs.getStringList(_tagsKey);
      final savedQueries = prefs.getStringList(_queriesKey);
      if (savedTags != null && _recentTags.isEmpty) {
        _recentTags.addAll(savedTags.take(_tagWindow));
      }
      if (savedQueries != null && _recentQueries.isEmpty) {
        _recentQueries.addAll(savedQueries.take(_queryWindow));
      }
    } catch (_) {
      // Si SharedPreferences no está listo, continúa con memoria en sesión.
    }
  }

  /// Selecciona la siguiente exploración musical combinando gusto aprendido, bandit UCB1 y hora.
  static BrowserMusicPick nextPick({
    String? currentTitle,
    String? currentArtist,
    bool? preferBeats,
    bool desktopMode = false,
    List<String> learnedTokens = const <String>[],
    List<String> learnedAuthors = const <String>[],
    int playedSec = 0,
    int durationSec = 0,
  }) {
    if (!_hydrated) unawaited(hydrate());
    final bandit = BrowserMusicAffinityBandit.instance;
    final combinedContext = <String>[
      if (currentTitle != null) currentTitle,
      if (currentArtist != null) currentArtist,
      ...learnedTokens.take(5),
      ...learnedAuthors.take(3),
    ].join(' ').toLowerCase().trim();

    final current = _detectEntry(combinedContext);
    bandit.recordPlaybackFeedback(
      playedSec: playedSec,
      durationSec: durationSec,
      overrideTag: current?.tag,
    );
    final customPick = _buildPersonalizedTastePick(
      hasCatalogMatch: current != null,
      currentTitle: currentTitle ?? '',
      currentArtist: currentArtist ?? '',
      preferBeats: preferBeats,
      learnedTokens: learnedTokens,
      learnedAuthors: learnedAuthors,
      recentQueries: _recentQueries,
      rng: _rng,
      desktopMode: desktopMode,
    );
    if (customPick != null) {
      if (customPick.query.isNotEmpty) {
        _pushWindow(_recentQueries, customPick.query, _queryWindow);
      }
      bandit.markServed(customPick.tag);
      unawaited(_persist());
      return customPick;
    }

    final baseCatalog = preferBeats == true
        ? <_MusicGenreEntry>[..._musicRapBeatCatalog, _musicTrapFallback]
        : (preferBeats == false
            ? <_MusicGenreEntry>[..._musicUrbanMelodicCatalog, ..._musicGlobalCatalog]
            : _musicDiscoveryCatalog);
    final fresh = baseCatalog
        .where((e) => !_recentTags.contains(e.tag) && e.tag != current?.tag)
        .toList();
    final pool = fresh.isNotEmpty
        ? fresh
        : baseCatalog.where((e) => e.tag != current?.tag).toList();

    final candidates = pool.isNotEmpty ? pool : baseCatalog;
    final chosen = bandit.selectWeighted<_MusicGenreEntry>(
      candidates: candidates,
      tagOf: (e) => e.tag,
      neighborTags: current?.neighbors.toSet() ?? const <String>{},
      rng: _rng,
    );
    final freshQueries = chosen.queries.where((q) => !_recentQueries.contains(q)).toList();
    final queryPool = freshQueries.isNotEmpty ? freshQueries : chosen.queries;
    final query = queryPool[_rng.nextInt(queryPool.length)];

    _pushWindow(_recentTags, chosen.tag, _tagWindow);
    _pushWindow(_recentQueries, query, _queryWindow);
    bandit.markServed(chosen.tag);
    unawaited(_persist());

    return _buildMusicPickUrl(
      tag: chosen.tag,
      label: chosen.label,
      query: query,
      desktopMode: desktopMode,
    );
  }

  /// Busca coincidencia por palabra completa (evita falsos positivos como "terapia" -> "rap").
  static _MusicGenreEntry? _detectEntry(String text) {
    if (text.isEmpty) return null;
    for (final entry in _musicDiscoveryCatalog) {
      for (final kw in entry.keywords) {
        if (_wordBoundaryMatch(text, kw)) return entry;
      }
    }
    return null;
  }

  static bool _wordBoundaryMatch(String text, String keyword) {
    final regex = _keywordRegexCache.putIfAbsent(
      keyword,
      () => RegExp(
        '(?<![a-z0-9áéíóúñ])${RegExp.escape(keyword)}(?![a-z0-9áéíóúñ])',
        caseSensitive: false,
      ),
    );
    return regex.hasMatch(text);
  }

  static void _pushWindow(List<String> list, String value, int maxLen) {
    list.remove(value);
    list.add(value);
    while (list.length > maxLen) {
      list.removeAt(0);
    }
  }

  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_tagsKey, List<String>.from(_recentTags));
      await prefs.setStringList(_queriesKey, List<String>.from(_recentQueries));
    } catch (_) {
      // Conserva el historial en memoria si falla el almacenamiento.
    }
  }
}
