/// Clientes HTTP de Wikipedia y DuckDuckGo para WebKnowledgeService.
///
/// QUÉ HACE:
/// Consulta las APIs públicas de resumen y búsqueda de Wikipedia (es/en) y DuckDuckGo
/// Instant Answer con timeout determinista de 8 segundos y cierre forzado de sockets.
///
/// CÓMO FUNCIONA:
/// Es una parte modular (`part of 'web_knowledge_service.dart'`) que transforma las
/// respuestas JSON en instancias de [WebKnowledgeResult] sin fugas de descriptores HTTP.
///
/// POR QUÉ EXISTE:
/// Separa el transporte HTTP público de la orquestación multifuente bajo SRP (< 199 líneas).

part of 'web_knowledge_service.dart';

extension _WebKnowledgeHttpProviders on WebKnowledgeService {
  /// Consulta la API REST v1 de Wikipedia para obtener el resumen de un artículo.
  Future<WebKnowledgeResult?> _fetchWikipediaSummary(
    String query, {
    required String lang,
  }) async {
    final encoded = Uri.encodeComponent(query.replaceAll(' ', '_'));
    final url = Uri.parse(
      'https://$lang.wikipedia.org/api/rest_v1/page/summary/$encoded',
    );
    final client = _createClient();
    try {
      client.connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(url).timeout(const Duration(seconds: 8));
      req.headers.set('User-Agent', 'NanoAgent/1.0 (Mobile Assistant)');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final extract = (data['extract'] as String?)?.trim();
      final title = (data['title'] as String?)?.trim() ?? query;
      final pageUrl = data['content_urls']?['desktop']?['page'] as String?;

      if (extract == null || extract.isEmpty) return null;

      return WebKnowledgeResult(
        query: query,
        title: title,
        summary: extract,
        sourceUrl: pageUrl ?? 'https://$lang.wikipedia.org/wiki/$encoded',
        found: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Ejecuta búsqueda por lista de artículos cuando el título exacto no coincide.
  Future<WebKnowledgeResult?> _searchWikipediaList(
    String query, {
    required String lang,
  }) async {
    final encoded = Uri.encodeComponent(query);
    final url = Uri.parse(
      'https://$lang.wikipedia.org/w/api.php?action=query&list=search&srsearch=$encoded&utf8=&format=json',
    );
    final client = _createClient();
    try {
      client.connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(url).timeout(const Duration(seconds: 8));
      req.headers.set('User-Agent', 'NanoAgent/1.0 (Mobile Assistant)');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final items =
          (data['query']?['search'] as List?)?.cast<Map<String, dynamic>>() ??
          [];
      if (items.isEmpty) return null;

      final first = items.first;
      final firstTitle = first['title'] as String? ?? query;

      final firstSummary = await _fetchWikipediaSummary(firstTitle, lang: lang);
      if (firstSummary != null && firstSummary.summary.isNotEmpty) {
        return firstSummary;
      }

      final snippets = <String>[];
      for (final item in items.take(4)) {
        final rawSnippet = (item['snippet'] as String? ?? '')
            .replaceAll(RegExp(r'<[^>]*>'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final title = item['title'] as String? ?? '';
        if (rawSnippet.isNotEmpty) {
          snippets.add('**$title**: $rawSnippet');
        }
      }

      return WebKnowledgeResult(
        query: query,
        title: firstTitle,
        summary: snippets.isNotEmpty ? snippets.first : '',
        snippets: snippets.skip(1).toList(),
        sourceUrl:
            'https://$lang.wikipedia.org/wiki/${Uri.encodeComponent(firstTitle)}',
        found: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Consulta la API Instant Answer de DuckDuckGo sin requerir credenciales.
  Future<WebKnowledgeResult?> _fetchDuckDuckGo(String query) async {
    final encoded = Uri.encodeComponent(query);
    final url = Uri.parse(
      'https://api.duckduckgo.com/?q=$encoded&format=json&no_html=1&skip_disambig=1',
    );
    final client = _createClient();
    try {
      client.connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(url).timeout(const Duration(seconds: 8));
      req.headers.set('User-Agent', 'NanoAgent/1.0 (Mobile Assistant)');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final abstractText = (data['AbstractText'] as String?)?.trim() ?? '';
      final heading = (data['Heading'] as String?)?.trim() ?? query;
      final sourceUrl = data['AbstractURL'] as String?;

      if (abstractText.isNotEmpty) {
        return WebKnowledgeResult(
          query: query,
          title: heading.isNotEmpty ? heading : query,
          summary: abstractText,
          sourceUrl: sourceUrl,
          found: true,
        );
      }

      final related =
          (data['RelatedTopics'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final snippets = <String>[];
      for (final topic in related.take(4)) {
        final text = (topic['Text'] as String?)?.trim() ?? '';
        if (text.isNotEmpty) snippets.add(text);
      }

      if (snippets.isNotEmpty) {
        return WebKnowledgeResult(
          query: query,
          title: heading.isNotEmpty ? heading : query,
          summary: snippets.first,
          snippets: snippets.skip(1).toList(),
          sourceUrl: sourceUrl,
          found: true,
        );
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
