/// Servicio de búsqueda y extracción de conocimiento en vivo desde la web.
///
/// QUÉ HACE:
/// Orquesta consultas concurrentes a motores públicos (SearXNG/Brave, Wikipedia y DuckDuckGo),
/// aplica caché con TTL y extrae contenido activo de pestañas de Chrome.
///
/// CÓMO FUNCIONA:
/// Contrasta respuestas multifuente y delega las peticiones HTTP a `web_knowledge_providers.part.dart`.
///
/// POR QUÉ EXISTE:
/// Proporciona grounding web verificable sin API keys de pago cumpliendo SRP (< 199 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'chrome_content_extractor.dart';
import 'structured_search_client.dart';
import 'web_knowledge_cache.dart';
import 'web_knowledge_models.dart';
import '../perception/nano_snapshot.dart';

export 'web_knowledge_models.dart';

part 'web_knowledge_providers.part.dart';

class WebKnowledgeService {
  static final WebKnowledgeCache _sharedCache = WebKnowledgeCache();

  final HttpClient Function()? _clientFactory;
  final WebKnowledgeCache? _cache;

  const WebKnowledgeService({
    HttpClient Function()? clientFactory,
    WebKnowledgeCache? cache,
  }) : _clientFactory = clientFactory,
       _cache = cache;

  HttpClient _createClient() => _clientFactory?.call() ?? HttpClient();

  /// Realiza una búsqueda web multifuente con caché TTL y devuelve una respuesta estructurada.
  Future<WebKnowledgeResult> search(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      return const WebKnowledgeResult(
        query: '',
        title: 'Búsqueda vacía',
        summary: 'Por favor ingresa un término de búsqueda.',
        found: false,
      );
    }

    final activeCache = _cache ?? _sharedCache;
    final cached = activeCache.get(cleanQuery);
    if (cached != null) return cached;

    final result = await _searchUncached(cleanQuery);
    activeCache.put(cleanQuery, result);
    return result;
  }

  Future<WebKnowledgeResult> _searchUncached(String cleanQuery) async {
    final structuredClient = StructuredSearchClient(
      clientFactory: _clientFactory,
    );

    final responses = await Future.wait([
      _fetchWikipediaSummary(cleanQuery, lang: 'es').catchError((_) => null),
      _fetchDuckDuckGo(cleanQuery).catchError((_) => null),
      structuredClient.search(cleanQuery).catchError((_) => null),
    ]);

    var wikiRes = responses[0];
    final ddgRes = responses[1];
    final structuredRes = responses[2];

    if (structuredRes != null &&
        structuredRes.found &&
        structuredRes.summary.trim().isNotEmpty &&
        (wikiRes == null || wikiRes.summary.isEmpty)) {
      return structuredRes;
    }

    if (wikiRes == null) {
      try {
        wikiRes = await _fetchWikipediaSummary(cleanQuery, lang: 'en');
      } catch (_) {}
    }

    if (wikiRes != null &&
        ddgRes != null &&
        wikiRes.summary.isNotEmpty &&
        ddgRes.summary.isNotEmpty) {
      final citations = <WebSourceCitation>[
        if (wikiRes.sourceUrl != null)
          WebSourceCitation(
            title: wikiRes.title,
            url: wikiRes.sourceUrl!,
            providerName: 'Wikipedia',
          ),
        if (ddgRes.sourceUrl != null)
          WebSourceCitation(
            title: ddgRes.title,
            url: ddgRes.sourceUrl!,
            providerName: 'DuckDuckGo Instant Answer',
          ),
      ];

      final combinedSnippets = <String>[
        ...wikiRes.snippets,
        if (ddgRes.summary != wikiRes.summary) ddgRes.summary,
        ...ddgRes.snippets,
      ];

      return WebKnowledgeResult(
        query: cleanQuery,
        title: wikiRes.title,
        summary: wikiRes.summary,
        snippets: combinedSnippets,
        citations: citations,
        found: true,
      );
    }

    if (wikiRes != null && wikiRes.summary.isNotEmpty) {
      return WebKnowledgeResult(
        query: cleanQuery,
        title: wikiRes.title,
        summary: wikiRes.summary,
        snippets: wikiRes.snippets,
        citations: [
          if (wikiRes.sourceUrl != null)
            WebSourceCitation(
              title: wikiRes.title,
              url: wikiRes.sourceUrl!,
              providerName: 'Wikipedia',
            ),
        ],
        found: true,
      );
    }

    if (ddgRes != null && ddgRes.summary.isNotEmpty) {
      return WebKnowledgeResult(
        query: cleanQuery,
        title: ddgRes.title,
        summary: ddgRes.summary,
        snippets: ddgRes.snippets,
        citations: [
          if (ddgRes.sourceUrl != null)
            WebSourceCitation(
              title: ddgRes.title,
              url: ddgRes.sourceUrl!,
              providerName: 'DuckDuckGo Instant Answer',
            ),
        ],
        found: true,
      );
    }

    try {
      final searchResult = await _searchWikipediaList(cleanQuery, lang: 'es');
      if (searchResult != null && searchResult.found) return searchResult;
    } catch (_) {}

    return WebKnowledgeResult(
      query: cleanQuery,
      title: 'Resultados de búsqueda: "$cleanQuery"',
      summary:
          'Se consultaron fuentes públicas pero no se obtuvo un extracto directo.',
      sourceUrl:
          'https://www.google.com/search?q=${Uri.encodeComponent(cleanQuery)}',
      found: false,
    );
  }

  /// Extrae el contenido directamente desde una pestaña activa de Chrome.
  WebKnowledgeResult extractFromChrome(NanoSnapshot snapshot) {
    const extractor = ChromeContentExtractor();
    final content = extractor.extract(snapshot);
    if (content.isEmpty) {
      return const WebKnowledgeResult(
        query: 'Chrome',
        title: 'Navegador Web',
        summary: 'No hay contenido web visible en Chrome actualmente.',
        found: false,
      );
    }

    return WebKnowledgeResult(
      query: content.title.isNotEmpty ? content.title : 'Chrome Web Content',
      title: content.title.isNotEmpty ? content.title : 'Página web en Chrome',
      summary: content.rawText.length > 2500
          ? '${content.rawText.substring(0, 2500)}…'
          : content.rawText,
      snippets: content.paragraphs.take(4).toList(),
      sourceUrl: content.url,
      found: true,
    );
  }
}
