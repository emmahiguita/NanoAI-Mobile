// Extrae el artículo de una página mediante un recorrido acotado del documento.

library;

import 'dart:convert';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

final class ReadabilityArticle {
  final String title, byline, siteName, publishedTime, excerpt, textContent, url;

  const ReadabilityArticle({
    required this.title,
    this.byline = '',
    this.siteName = '',
    this.publishedTime = '',
    this.excerpt = '',
    required this.textContent,
    this.url = '',
  });

  bool get hasContent => textContent.trim().length >= 40;

  Map<String, Object?> toJson() => {
    'title': title, 'byline': byline, 'siteName': siteName,
    'publishedTime': publishedTime, 'excerpt': excerpt,
    'textContent': textContent, 'url': url,
  };
}

abstract final class BrowserReadabilityExtractor {
  /// Lee metadatos y texto principal sin copiar ni mutar el DOM.
  static const String readabilityCloneJs = '''
(function() {
  try {
    var getMeta = function(sel) {
      var el = document.querySelector(sel);
      return el ? (el.getAttribute("content") || "").trim() : "";
    };
    var title = getMeta('meta[property="og:title"]') || document.title || "";
    var siteName = getMeta('meta[property="og:site_name"]') || location.hostname || "";
    var byline = getMeta('meta[name="author"]') || getMeta('meta[property="article:author"]') || "";
    var publishedTime = getMeta('meta[property="article:published_time"]') || getMeta('meta[name="date"]') || "";
    var excerpt = getMeta('meta[property="og:description"]') || getMeta('meta[name="description"]') || "";
    var root = document.querySelector("article") || document.querySelector("main") ||
      document.querySelector("[role='main']") || document.body;
    if (!root) return "";
    var noise = "script,style,noscript,svg,nav,footer,header,aside,form,iframe,[role='navigation'],[role='banner'],[aria-hidden='true'],[hidden]";
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
      acceptNode: function(node) {
        if (node.nodeType === 1) {
          return node.matches(noise) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_SKIP;
        }
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    var chunks = [], left = 8000, visited = 0, previousBlock = null;
    while (left > 0 && visited++ < 6000 && walker.nextNode()) {
      var node = walker.currentNode;
      var text = node.nodeValue.slice(0, left).replace(/\\s+/g, " ").trim();
      if (!text) continue;
      var block = node.parentElement.closest("p,h1,h2,h3,h4,li,blockquote");
      if (chunks.length) chunks.push(block && block !== previousBlock ? "\\n" : " ");
      chunks.push(text);
      previousBlock = block;
      left -= text.length + 1;
    }
    var textContent = chunks.join("");
    if (!excerpt) excerpt = textContent.substring(0, 240);
    return JSON.stringify({
      title: title, byline: byline, siteName: siteName,
      publishedTime: publishedTime, excerpt: excerpt,
      textContent: textContent.substring(0, 8000), url: location.href
    });
  } catch (e) { return ""; }
})();
''';

  /// Extrae el artículo estructurado desde un `InAppWebViewController` sin mutar su DOM.
  static Future<ReadabilityArticle?> extractFromController(InAppWebViewController controller) async {
    try {
      final raw = await controller.evaluateJavascript(source: readabilityCloneJs)
          .timeout(const Duration(seconds: 3));
      if (raw == null) return null;
      final decoded = jsonDecode(raw.toString());
      if (decoded is Map<String, dynamic>) {
        final article = ReadabilityArticle(
          title: (decoded['title'] as String?)?.trim() ?? '',
          byline: (decoded['byline'] as String?)?.trim() ?? '',
          siteName: (decoded['siteName'] as String?)?.trim() ?? '',
          publishedTime: (decoded['publishedTime'] as String?)?.trim() ?? '',
          excerpt: (decoded['excerpt'] as String?)?.trim() ?? '',
          textContent: (decoded['textContent'] as String?)?.trim() ?? '',
          url: (decoded['url'] as String?)?.trim() ?? '',
        );
        return article.hasContent ? article : null;
      }
    } catch (_) {}
    return null;
  }

  /// Extrae un `ReadabilityArticle` desde HTML crudo en segundo plano sin tocar pestañas visibles.
  static ReadabilityArticle parseHtml(String rawHtml, {String url = ''}) {
    final titleMatch = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(rawHtml);
    final title = _decodeEntities(titleMatch?.group(1) ?? '').trim();
    final descMatch = RegExp(r'<meta[^>]+(?:name="description"|property="og:description")[^>]+content="([^"]+)"', caseSensitive: false).firstMatch(rawHtml);
    final excerpt = _decodeEntities(descMatch?.group(1) ?? '').trim();

    var cleaned = rawHtml.replaceAll(
      RegExp(r'<(script|style|noscript|nav|footer|header|aside|svg|form)[^>]*>.*?</\1>', caseSensitive: false, dotAll: true),
      ' ',
    );
    final articleMatch = RegExp(r'<(article|main)[^>]*>(.*?)</\1>', caseSensitive: false, dotAll: true).firstMatch(cleaned);
    if (articleMatch != null) cleaned = articleMatch.group(2) ?? cleaned;

    final pMatches = RegExp(r'<p[^>]*>(.*?)</p>', caseSensitive: false, dotAll: true).allMatches(cleaned);
    final paragraphs = <String>[];
    for (final m in pMatches) {
      final pText = _stripTags(m.group(1) ?? '');
      if (pText.length >= 35) paragraphs.add(pText);
      if (paragraphs.length >= 12) break;
    }

    final textContent = paragraphs.isNotEmpty ? paragraphs.join(' ') : _stripTags(cleaned);
    final bounded = textContent.length > 4000 ? textContent.substring(0, 4000) : textContent;
    return ReadabilityArticle(
      title: title,
      excerpt: excerpt.isNotEmpty ? excerpt : (paragraphs.isNotEmpty ? paragraphs.first : ''),
      textContent: bounded,
      url: url,
    );
  }

  static String _stripTags(String html) => _decodeEntities(
        html.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' '),
      ).trim();

  static String _decodeEntities(String input) => input
      .replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"').replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<').replaceAll('&gt;', '>');
}
