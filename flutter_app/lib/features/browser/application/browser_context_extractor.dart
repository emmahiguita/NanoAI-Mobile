import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../infrastructure/browser_security_firewall.dart';
import 'browser_readability_extractor.dart';

class BrowserContextExtractor {
  static const _bridgeTimeout = Duration(seconds: 3);
  /// Extrae el texto actualmente seleccionado por el usuario en la página web.
  static Future<String?> extractSelection(
    InAppWebViewController controller,
  ) async {
    try {
      final jsResult = await controller.evaluateJavascript(
        source: 'window.getSelection()?.toString().slice(0, 8000) || "";',
      ).timeout(_bridgeTimeout);
      if (jsResult != null && jsResult.toString().trim().isNotEmpty) {
        return jsResult.toString().trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Extrae el artículo principal usando Readability sobre una copia del DOM,
  /// con fallback a texto plano limpio.
  static Future<String?> extractFullPageText(
    InAppWebViewController controller,
  ) async {
    final article = await BrowserReadabilityExtractor.extractFromController(
      controller,
    );
    if (article != null && article.hasContent) {
      final header = [
        if (article.title.isNotEmpty) 'Título: ${article.title}',
        if (article.byline.isNotEmpty) 'Autor: ${article.byline}',
        if (article.publishedTime.isNotEmpty) 'Fecha: ${article.publishedTime}',
      ].join(' | ');
      return header.isNotEmpty
          ? '$header\n\n${article.textContent}'
          : article.textContent;
    }
    try {
      final jsResult = await controller.evaluateJavascript(
        source: '''
          (function() {
            var body = document.body;
            if (!body) return "";
            var walker = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
            var parts = [], remaining = 8000, visited = 0;
            while (remaining > 0 && visited++ < 6000 && walker.nextNode()) {
              var node = walker.currentNode;
              if (!node.parentElement ||
                  node.parentElement.closest('script,style,noscript,form,svg,[hidden]')) continue;
              var text = node.nodeValue.slice(0, remaining).trim();
              if (!text) continue;
              parts.push(text);
              remaining -= text.length + 1;
            }
            return parts.join(' ');
          })();
        ''',
      ).timeout(_bridgeTimeout);
      if (jsResult != null && jsResult.toString().trim().isNotEmpty) {
        return jsResult.toString().trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Extrae el contexto web sanitizado para ser transferido directamente al módulo de Chat.
  static Future<String?> getSanitizedContext({
    required InAppWebViewController controller,
    required String sourceUrl,
    required String pageTitle,
    required bool Function() isCurrent,
  }) async {
    final expected = Uri.tryParse(sourceUrl);
    Future<bool> documentMatches() async {
      if (expected == null || !isCurrent()) return false;
      try {
        final current = await controller.getUrl().timeout(_bridgeTimeout);
        return current?.uriValue == expected && isCurrent();
      } catch (_) {
        return false;
      }
    }

    if (!await documentMatches()) return null;
    final selection = await extractSelection(controller);
    if (!await documentMatches()) return null;
    final rawText = selection ?? await extractFullPageText(controller);
    if (!await documentMatches()) return null;

    if (rawText == null || rawText.isEmpty) {
      return null;
    }

    // Limitar longitud para no saturar el context window (ej. 8000 caracteres max)
    final truncated = rawText.length > 8000
        ? '${rawText.substring(0, 8000)}\n... [Texto truncado por límite de longitud]'
        : rawText;

    return BrowserSecurityFirewall.sanitizeWebContentForLLM(
      rawContent: truncated,
      sourceUrl: expected!.replace(query: '', fragment: '', userInfo: '').toString(),
      pageTitle: pageTitle,
    );
  }
}
