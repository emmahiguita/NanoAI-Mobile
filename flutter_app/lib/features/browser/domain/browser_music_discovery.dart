// browser_music_discovery.dart — Motor adaptativo `musicaTE` v5 de descubrimiento variado afín al gusto.
//
// QUÉ HACE:
// Orquesta exploraciones musicales en YouTube combinando la pista activa, el perfil aprendido
// (`learnedTokens` y `learnedAuthors`) y un grafo multigénero con una familia tropical/caribeña
// separada que recibe cuota propia de aparición.
//
// CÓMO FUNCIONA:
// - `browser_music_pool.part.dart` elige el pool por intención (Beats / Temas / automático) y
//   reserva la cuota tropical; `browser_music_taste_ring.part.dart` genera las búsquedas por perfil.
// - El bandit recibe el tiempo escuchado de la pista ANTERIOR y lo atribuye al último tag servido.
// - Excluye etiquetas (`_tagWindow = 8`) y consultas (`_queryWindow = 24`) recientes.
//
// POR QUÉ EXISTE:
// Ofrece variedad real alineada a los gustos individuales de cada usuario en YouTube (< 199 líneas).
library;

import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'browser_music_affinity_bandit.dart';

part 'browser_music_catalog.part.dart';
part 'browser_music_catalog_tropical.part.dart';
part 'browser_music_catalog_world_beats.part.dart';
part 'browser_music_catalog_urban.part.dart';
part 'browser_music_catalog_global.part.dart';
part 'browser_music_pool.part.dart';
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

  /// Selecciona la siguiente exploración combinando gusto aprendido, cuota tropical y bandit UCB1.
  ///
  /// [playedSec]/[durationSec] describen la pista anterior, no la que suena ahora.
  static BrowserMusicPick nextPick({
    String? currentTitle,
    String? currentArtist,
    bool? preferBeats,
    bool forceTropical = false,
    String? forcedTag,
    bool desktopMode = false,
    List<String> learnedTokens = const <String>[],
    List<String> learnedAuthors = const <String>[],
    int playedSec = 0,
    int durationSec = 0,
  }) {
    if (!_hydrated) unawaited(hydrate());
    final bandit = BrowserMusicAffinityBandit.instance;
    final nowText = _normalizeMusicText('${currentTitle ?? ''} ${currentArtist ?? ''}');
    final learnedText = _normalizeMusicText(
      <String>[...learnedTokens.take(5), ...learnedAuthors.take(3)].join(' '),
    );
    // La pista actual manda; el perfil previo solo clasifica si el título no revela género.
    final current =
        _detectMusicEntry(nowText, preferBeats: preferBeats) ??
        _detectMusicEntry(learnedText, preferBeats: preferBeats);
    // Sin overrideTag: el feedback se atribuye al último tag servido (la pista que terminó).
    bandit.recordPlaybackFeedback(playedSec: playedSec, durationSec: durationSec);

    final forcedEntry = _findEntryByTag(forcedTag);
    if (forcedEntry != null) {
      final query = _pickFreshQuery(forcedEntry, _recentQueries, _rng);
      _pushWindow(_recentQueries, query, _queryWindow);
      bandit.markServed(forcedEntry.tag);
      unawaited(_persist());
      return _buildMusicPickUrl(
        tag: forcedEntry.tag,
        label: forcedEntry.label,
        query: query,
        desktopMode: desktopMode,
      );
    }

    final customPick = forceTropical
        ? null
        : _buildPersonalizedTastePick(
            hasCatalogMatch: current != null,
            tropicalContext: _isTropicalTag(current?.tag),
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

    final baseCatalog = _resolveCatalogPool(
      preferBeats: preferBeats,
      forceTropical: forceTropical,
      current: current,
      rng: _rng,
    );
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
    final query = _pickFreshQuery(chosen, _recentQueries, _rng);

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
