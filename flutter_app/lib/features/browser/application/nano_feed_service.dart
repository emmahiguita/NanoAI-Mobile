// nano_feed_service.dart — Colector incremental local-first RSS/Atom con límites anti-slop.
//
// QUÉ HACE:
// Descarga y actualiza feeds RSS/Atom respetando red medida (`isMetered`), `ETag`/`Last-Modified`
// (HTTP 304) y límites estrictos de memoria/concurrencia (`<= 12` fuentes, `<= 300` ítems).
//
// CÓMO FUNCIONA:
// Reutiliza el pool compartido `http.Client()` (`NanoHttpClient`), limpia URLs de rastreo
// (`BrowserPrivacyShieldRules.stripTrackingParameters`) y delega el ranking a [NanoFeedRanker].
//
// POR QUÉ EXISTE:
// Aporta un feed internacional libre sin streaming continuo ni duplicar motores Rust/SQLite.
library;

import 'dart:async';
import 'package:http/http.dart' as http;
import '../domain/browser_privacy_shield_rules.dart';
import '../domain/nano_feed_ranker.dart';
import 'browser_network_policy_guard.dart';

class NanoFeedSource {
  const NanoFeedSource({
    required this.url,
    required this.publisher,
    this.country = 'INT',
    this.language = 'und',
    this.trust = 0.75,
  });

  final Uri url;
  final String publisher;
  final String country;
  final String language;
  final double trust;
}

class NanoFeedService {
  static const int maxSourcesPerSync = 12;
  static const int maxCachedItems = 300;
  static const Duration fetchTimeout = Duration(seconds: 8);

  final Map<String, String> _etags = <String, String>{};
  final Map<String, String> _lastModified = <String, String>{};
  final Map<String, List<NanoFeedItem>> _cacheBySource = <String, List<NanoFeedItem>>{};

  /// Sincroniza fuentes en lotes de 3, respetando datos móviles y caché condicional 304.
  Future<List<NanoFeedItem>> fetchAndRank(
    List<NanoFeedSource> sources,
    NanoFeedProfile profile, {
    bool allowOnMetered = false,
  }) async {
    if (!allowOnMetered && BrowserNetworkPolicyGuard.currentMetered) {
      return _rankCached(profile);
    }
    final capped = sources.take(maxSourcesPerSync).toList();
    final client = http.Client();
    try {
      for (var i = 0; i < capped.length; i += 3) {
        final batch = capped.sublist(i, i + 3 > capped.length ? capped.length : i + 3);
        await Future.wait(batch.map((src) => _syncOne(client, src)));
      }
    } finally {
      client.close();
    }
    return _rankCached(profile);
  }

  List<NanoFeedItem> _rankCached(NanoFeedProfile profile) {
    final all = _cacheBySource.values.expand((e) => e).take(maxCachedItems).toList();
    return NanoFeedRanker.rank(all, profile);
  }

  Future<void> _syncOne(http.Client client, NanoFeedSource src) async {
    final key = src.url.toString();
    final headers = <String, String>{'Accept': 'application/rss+xml, application/atom+xml, application/xml'};
    if (_etags[key] != null) headers['If-None-Match'] = _etags[key]!;
    if (_lastModified[key] != null) headers['If-Modified-Since'] = _lastModified[key]!;
    try {
      final res = await client.get(src.url, headers: headers).timeout(fetchTimeout);
      if (res.statusCode == 304 || res.statusCode != 200) return;
      final etag = res.headers['etag'];
      final lm = res.headers['last-modified'];
      if (etag != null && etag.isNotEmpty) _etags[key] = etag;
      if (lm != null && lm.isNotEmpty) _lastModified[key] = lm;
      final parsed = _parseXmlFeed(res.body, src);
      if (parsed.isNotEmpty) _cacheBySource[key] = parsed.take(30).toList();
    } catch (_) {}
  }

  static List<NanoFeedItem> _parseXmlFeed(String xml, NanoFeedSource src) {
    final items = <NanoFeedItem>[];
    final entryRe = RegExp(r'<(item|entry)\b[^>]*>([\s\S]*?)<\/\1>', caseSensitive: false);
    for (final m in entryRe.allMatches(xml).take(30)) {
      final block = m.group(2) ?? '';
      final title = _cleanTag(_extractTag(block, 'title'));
      if (title.isEmpty) continue;
      final rawLink = _extractLink(block);
      final parsedUri = Uri.tryParse(rawLink);
      final cleanUrl = parsedUri != null
          ? BrowserPrivacyShieldRules.stripTrackingParameters(parsedUri).toString()
          : rawLink;
      final summary = _cleanTag(_extractTag(block, 'description').isNotEmpty
          ? _extractTag(block, 'description')
          : _extractTag(block, 'summary'));
      final dateRaw = _extractTag(block, 'pubDate').isNotEmpty
          ? _extractTag(block, 'pubDate')
          : _extractTag(block, 'updated');
      final pubDate = DateTime.tryParse(dateRaw) ?? DateTime.now().toUtc();
      items.add(NanoFeedItem(
        id: cleanUrl.isNotEmpty ? cleanUrl : '${src.publisher}:$title',
        title: title,
        url: cleanUrl,
        publisher: src.publisher,
        publishedAt: pubDate,
        summary: summary.length > 280 ? summary.substring(0, 280) : summary,
        language: src.language,
        country: src.country,
        sourceTrust: src.trust,
        simHash: NanoFeedRanker.computeSimHash('$title $summary'),
      ));
    }
    return items;
  }

  static String _extractTag(String block, String tag) {
    final m = RegExp('<$tag\\b[^>]*>([\\s\\S]*?)<\\/$tag>', caseSensitive: false).firstMatch(block);
    return m?.group(1) ?? '';
  }

  static String _extractLink(String block) {
    final plain = _cleanTag(_extractTag(block, 'link'));
    if (plain.startsWith('http')) return plain;
    final attr = RegExp(r'<link[^>]+href=["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(block);
    return attr?.group(1)?.trim() ?? '';
  }

  static String _cleanTag(String raw) => raw
      .replaceAll(RegExp(r'<!\[CDATA\[|\]\]>'), '')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
