// nano_feed_ranker.dart — Motor local-first determinista de ranking y deduplicación de feeds.
//
// QUÉ HACE:
// Deduplica noticias repetidas con SimHash de 64 bits (distancia Hamming <= 3) y ordena
// elementos por relevancia BM25-lite, actualidad, confiabilidad, diversidad y modo libre.
//
// CÓMO FUNCIONA:
// Opera 100 % en memoria en Dart sin dependencias externas ni llamadas por ítem a LLMs,
// aplicando tope por publicador (`maxPerPublisher = 3`) para evitar burbujas informativas.
//
// POR QUÉ EXISTE:
// Da control auditable y personalizable por usuario sin duplicar motores pesados en Rust.
library;

import 'dart:math' as math;

class NanoFeedItem {
  const NanoFeedItem({
    required this.id,
    required this.title,
    required this.url,
    required this.publisher,
    required this.publishedAt,
    this.summary = '',
    this.language = 'und',
    this.country = 'INT',
    this.sourceTrust = 0.7,
    this.simHash = 0,
  });

  final String id;
  final String title;
  final String url;
  final String publisher;
  final DateTime publishedAt;
  final String summary;
  final String language;
  final String country;
  final double sourceTrust;
  final int simHash;
}

class NanoFeedProfile {
  const NanoFeedProfile({
    this.boostTopics = const [],
    this.muteTopics = const [],
    this.freeMode = false,
    this.topicWeight = 0.35,
    this.recencyWeight = 0.25,
    this.trustWeight = 0.15,
    this.diversityWeight = 0.15,
    this.discoveryWeight = 0.10,
    this.maxPerPublisher = 3,
  });

  final List<String> boostTopics;
  final List<String> muteTopics;
  final bool freeMode;
  final double topicWeight;
  final double recencyWeight;
  final double trustWeight;
  final double diversityWeight;
  final double discoveryWeight;
  final int maxPerPublisher;
}

abstract final class NanoFeedRanker {
  /// Calcula SimHash de 64 bits sobre 3-word shingles para detectar casi-duplicados.
  static int computeSimHash(String text) {
    final words = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();
    if (words.isEmpty) return 0;
    final weights = List<int>.filled(64, 0);
    final limit = words.length < 3 ? 1 : words.length - 2;
    for (var i = 0; i < limit; i++) {
      final shingle = words.length < 3
          ? words.join(' ')
          : '${words[i]} ${words[i + 1]} ${words[i + 2]}';
      final h = _fnv1a64(shingle);
      for (var b = 0; b < 64; b++) {
        weights[b] += ((h >> b) & 1) == 1 ? 1 : -1;
      }
    }
    var out = 0;
    for (var b = 0; b < 64; b++) {
      if (weights[b] > 0) out |= (1 << b);
    }
    return out;
  }

  static int hammingDistance(int a, int b) {
    var x = a ^ b;
    var count = 0;
    while (x != 0) {
      x &= (x - 1);
      count++;
    }
    return count;
  }

  /// Filtra silenciados, deduplica por SimHash (<= 3 bits) y aplica ranking con diversidad.
  static List<NanoFeedItem> rank(
    List<NanoFeedItem> items,
    NanoFeedProfile profile, {
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now().toUtc();
    final mute = profile.muteTopics.map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toList();
    final boost = profile.boostTopics.map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toList();

    final deduped = <NanoFeedItem>[];
    final seenHashes = <int>[];
    for (final item in items) {
      final text = '${item.title} ${item.summary}'.toLowerCase();
      if (!profile.freeMode && mute.any(text.contains)) continue;
      final hash = item.simHash != 0 ? item.simHash : computeSimHash(text);
      if (hash != 0 && seenHashes.any((h) => hammingDistance(h, hash) <= 3)) continue;
      if (hash != 0) seenHashes.add(hash);
      deduped.add(item);
    }

    final scored = <(NanoFeedItem, double)>[];
    final seenCountries = <String>{};
    for (final item in deduped) {
      final text = '${item.title} ${item.summary}'.toLowerCase();
      final ageHours = math.max(0.0, refNow.difference(item.publishedAt.toUtc()).inMinutes / 60.0);
      final recency = math.exp(-ageHours / 24.0);
      final topicScore = profile.freeMode ? 0.5 : _bm25Lite(text, boost);
      final isNewCountry = seenCountries.add(item.country);
      final diversity = isNewCountry ? 1.0 : 0.3;
      final discovery = ((item.id.hashCode & 0xff) / 255.0);
      final total =
          profile.topicWeight * topicScore +
          profile.recencyWeight * recency +
          profile.trustWeight * item.sourceTrust.clamp(0.0, 1.0) +
          profile.diversityWeight * diversity +
          profile.discoveryWeight * discovery;
      scored.add((item, total));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));

    final result = <NanoFeedItem>[];
    final pubCounts = <String, int>{};
    for (final entry in scored) {
      final pub = entry.$1.publisher;
      final cnt = pubCounts[pub] ?? 0;
      if (cnt >= profile.maxPerPublisher) continue;
      pubCounts[pub] = cnt + 1;
      result.add(entry.$1);
    }
    return result;
  }

  static double _bm25Lite(String text, List<String> terms) {
    if (terms.isEmpty) return 0.5;
    var hits = 0.0;
    const k1 = 1.2;
    for (final term in terms) {
      if (!text.contains(term)) continue;
      final tf = term.allMatches(text).length.toDouble();
      hits += (tf * (k1 + 1)) / (tf + k1);
    }
    return (hits / math.min(terms.length, 4)).clamp(0.0, 1.0);
  }

  static int _fnv1a64(String s) {
    var h = 0xcbf29ce484222325;
    for (final unit in s.codeUnits) {
      h ^= unit;
      h = (h * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return h;
  }
}
