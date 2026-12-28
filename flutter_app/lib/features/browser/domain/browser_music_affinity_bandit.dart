// browser_music_affinity_bandit.dart — Motor local Multi-Armed Bandit (UCB1 + Softmax + Circadiano).
//
// QUÉ HACE:
// Aprende en el dispositivo qué géneros/estilos terminas de escuchar vs cuáles saltas rápido,
// pondera afinidad por franja horaria (madrugada/mañana/tarde/noche) y selecciona el siguiente
// género con equilibrio matemático exploración/explotación (sin depender de servidores externos).
//
// CÓMO FUNCIONA:
// - Señal implícita real (`playedSec / durationSec`): skip temprano (<18% o <15s) penaliza (-1.2)
//   y activa enfriamiento de 20 min tras 2 skips; escucha completa (>=68%) premia (+1.6).
// - Decaimiento exponencial (0.94) para adaptarse a cambios de ánimo recientes.
// - Selección por Softmax con bono de exploración UCB1 `sqrt(ln(N) / (plays + 1))`.
//
// POR QUÉ EXISTE:
// Supera la selección aleatoria uniforme de v3 acercando la personalización local a plataformas
// comerciales sin perder privacidad ni exceder < 170 líneas (SRP).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Perfil adaptativo de afinidad musical por género y franja horaria (100% local).
class BrowserMusicAffinityBandit {
  BrowserMusicAffinityBandit._();
  static final BrowserMusicAffinityBandit instance = BrowserMusicAffinityBandit._();

  static const String _storeKey = 'nano_music_bandit_v4';
  static const double _decay = 0.94;
  static const Duration _skipCooldown = Duration(minutes: 20);

  final Map<String, double> _tagScore = <String, double>{};
  final Map<String, int> _tagPlays = <String, int>{};
  final Map<String, int> _tagSkips = <String, int>{};
  final Map<String, double> _slotScore = <String, double>{};
  final Map<String, DateTime> _suppressedUntil = <String, DateTime>{};
  String? _lastTag;
  int _totalPlays = 1;
  bool _hydrated = false;

  /// Franja circadiana actual (`0=madrugada`, `1=mañana`, `2=tarde`, `3=noche`).
  static String currentTimeBucket([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 6) return 'dawn';
    if (h < 12) return 'morning';
    if (h < 18) return 'afternoon';
    return 'night';
  }

  /// Carga el estado del bandit desde disco de forma idempotente y segura.
  Future<void> hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storeKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _totalPlays = max(1, (data['total'] as num?)?.toInt() ?? 1);
      (data['scores'] as Map?)?.forEach((k, v) => _tagScore['$k'] = (v as num).toDouble());
      (data['plays'] as Map?)?.forEach((k, v) => _tagPlays['$k'] = (v as num).toInt());
      (data['slots'] as Map?)?.forEach((k, v) => _slotScore['$k'] = (v as num).toDouble());
    } catch (_) {
      // Estado corrupto: reinicia limpio en memoria.
    }
  }

  /// Registra el tiempo real escuchado de la pista anterior (ignora arranques en frío < 2 s).
  void recordPlaybackFeedback({
    required int playedSec,
    required int durationSec,
    String? overrideTag,
  }) {
    final tag = overrideTag ?? _lastTag;
    if (tag == null || tag.isEmpty || durationSec < 25 || playedSec < 2) return;
    final ratio = (playedSec / durationSec).clamp(0.0, 1.0);
    final slotKey = '${currentTimeBucket()}:$tag';

    final double delta;
    if (ratio < 0.18 || playedSec < 15) {
      delta = -1.2;
      final skips = (_tagSkips[tag] ?? 0) + 1;
      _tagSkips[tag] = skips;
      if (skips >= 2) _suppressedUntil[tag] = DateTime.now().add(_skipCooldown);
    } else if (ratio >= 0.68) {
      delta = 1.6;
      _tagSkips[tag] = 0;
      _suppressedUntil.remove(tag);
    } else {
      delta = 0.35;
      _tagSkips[tag] = 0;
    }

    _tagScore[tag] = ((_tagScore[tag] ?? 0.0) * _decay + delta).clamp(-4.0, 8.0);
    _slotScore[slotKey] = ((_slotScore[slotKey] ?? 0.0) * _decay + delta).clamp(-4.0, 8.0);
    _tagPlays[tag] = (_tagPlays[tag] ?? 0) + 1;
    _totalPlays++;
    unawaited(_persist());
  }

  /// Marca la etiqueta recién seleccionada para evaluarla en la siguiente transición.
  void markServed(String tag) {
    _lastTag = tag;
  }

  /// Elige un candidato mediante Softmax ponderado con UCB1, afinidad horaria y anti-skip.
  T selectWeighted<T>({
    required List<T> candidates,
    required String Function(T) tagOf,
    required Set<String> neighborTags,
    required Random rng,
  }) {
    if (candidates.length == 1) return candidates.first;
    final now = DateTime.now();
    final active = candidates.where((c) {
      final until = _suppressedUntil[tagOf(c)];
      return until == null || now.isAfter(until);
    }).toList();
    final pool = active.isNotEmpty ? active : candidates;

    final bucket = currentTimeBucket(now);
    final logN = log(_totalPlays + 1);
    final weights = <double>[];
    var sum = 0.0;
    for (final item in pool) {
      final tag = tagOf(item);
      final global = _tagScore[tag] ?? 0.0;
      final slot = _slotScore['$bucket:$tag'] ?? 0.0;
      final plays = _tagPlays[tag] ?? 0;
      final ucb = 0.75 * sqrt(logN / (plays + 1));
      final neighborBoost = neighborTags.contains(tag) ? 0.55 : 0.0;
      final score = (global + 0.65 * slot + ucb + neighborBoost).clamp(-4.0, 10.0);
      final w = exp(score / 0.85);
      weights.add(w);
      sum += w;
    }
    var roll = rng.nextDouble() * sum;
    for (var i = 0; i < pool.length; i++) {
      roll -= weights[i];
      if (roll <= 0) return pool[i];
    }
    return pool.last;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storeKey,
        jsonEncode({
          'total': _totalPlays,
          'scores': _tagScore,
          'plays': _tagPlays,
          'slots': _slotScore,
        }),
      );
    } catch (_) {}
  }
}
