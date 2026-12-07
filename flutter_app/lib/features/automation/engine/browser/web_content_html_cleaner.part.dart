/// Limpieza de documentos HTML y decodificación de entidades para WebContentFormatter.
///
/// QUÉ HACE:
/// Extrae `<title>`, `<meta name="description">` y párrafos principales de un HTML crudo,
/// eliminando bloques `<script>`, `<style>`, `<nav>`, `<header>`, `<footer>`, `<aside>` y `<svg>`.
///
/// CÓMO FUNCIONA:
/// Es una parte modular (`part of 'web_content_formatter.dart'`) que decodifica entidades HTML
/// y filtra ruido de banners de cookies o enlaces cortos.
///
/// POR QUÉ EXISTE:
/// Aísla el parser HTML bajo SRP para mantener `web_content_formatter.dart` < 199 líneas.

part of 'web_content_formatter.dart';

extension _WebContentHtmlCleaner on WebContentFormatter {
  /// Formateo y limpieza de HTML extrayendo contenido útil y descartando ruido SEO.
  String _formatHtml(String html, Uri uri, int statusCode) {
    final titleMatch = RegExp(
      r'<title[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    var title =
        titleMatch?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    title = _decodeHtmlEntities(title);

    final descMatch =
        RegExp(
          r'<meta[^>]*name="description"[^>]*content="([^"]*)"',
          caseSensitive: false,
        ).firstMatch(html) ??
        RegExp(
          r'<meta[^>]*content="([^"]*)"[^>]*name="description"',
          caseSensitive: false,
        ).firstMatch(html);
    var description = descMatch?.group(1)?.trim() ?? '';
    description = _decodeHtmlEntities(description);

    var clean = html;
    for (final tag in ['script', 'style', 'nav', 'header', 'footer', 'aside', 'svg']) {
      clean = clean.replaceAll(
        RegExp('<$tag[\\s\\S]*?</$tag>', caseSensitive: false),
        ' ',
      );
    }
    clean = clean.replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ');
    clean = clean.replaceAll(
      RegExp(r'<(?:p|div|br|h[1-6]|li)[^>]*>', caseSensitive: false),
      '\n',
    );
    clean = clean.replaceAll(RegExp(r'<[^>]*>'), ' ');
    clean = _decodeHtmlEntities(clean);

    final lines = clean
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where(
          (l) =>
              l.length > 25 &&
              !l.toLowerCase().contains('cookie') &&
              !l.toLowerCase().contains('privacy policy'),
        )
        .toList();

    final mainParagraphs = lines.take(5).join('\n\n');
    final buffer = StringBuffer();
    if (title.isNotEmpty) {
      buffer.writeln('### 🌐 $title\n');
    } else {
      buffer.writeln('### 🌐 Contenido Web: ${uri.host}\n');
    }

    if (description.isNotEmpty) {
      buffer.writeln('> $description\n');
    }

    if (mainParagraphs.isNotEmpty) {
      buffer.writeln(mainParagraphs);
    } else {
      buffer.writeln(
        'Página cargada exitosamente sin extracto de texto principal.',
      );
    }

    buffer.writeln('\n---\n🔍 *Fuente original:* $uri');
    return buffer.toString().trim();
  }

  /// Formateo de texto plano limpio con truncado seguro a 2000 caracteres.
  String _formatPlainText(String text, Uri uri, int statusCode) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final preview = clean.length > 2000
        ? '${clean.substring(0, 2000)}…'
        : clean;

    return '### 🌐 ${uri.host}\n\n'
        '$preview\n\n'
        '🔍 *Fuente:* $uri';
  }

  String _humanizeKey(String key) {
    if (key.isEmpty) return key;
    return key
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(' ')
        .map(
          (w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '',
        )
        .join(' ');
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#39;', "'")
        .replaceAll('&mdash;', '—');
  }
}
