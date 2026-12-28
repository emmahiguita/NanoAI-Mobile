part of 'epub_book_parser.dart';

/// Utilidades de índice (`nav.xhtml`/`toc.ncx`) y limpieza XHTML para [EpubBookDocument].
extension _EpubBookHelpers on EpubBookDocument {
  static Map<String, String> readTocTitles(
    Archive archive,
    String opfDir, {
    String? navHref,
    String? ncxHref,
  }) {
    final titles = <String, String>{};
    if (navHref != null) {
      final entry = findEntry(archive, resolvePath(opfDir, navHref));
      if (entry != null) {
        try {
          final doc = XmlDocument.parse(utf8.decode(entry.content as List<int>, allowMalformed: true));
          for (final a in doc.findAllElements('a')) {
            final href = normalizeHref(a.getAttribute('href') ?? '');
            final label = a.innerText.replaceAll(RegExp(r'\s+'), ' ').trim();
            if (href.isNotEmpty && label.isNotEmpty) titles.putIfAbsent(href, () => label);
          }
        } catch (_) {}
      }
    }
    if (titles.isEmpty && ncxHref != null) {
      final entry = findEntry(archive, resolvePath(opfDir, ncxHref));
      if (entry != null) {
        try {
          final doc = XmlDocument.parse(utf8.decode(entry.content as List<int>, allowMalformed: true));
          for (final np in doc.findAllElements('navPoint')) {
            final label = np.findAllElements('text').firstOrNull?.innerText.trim() ?? '';
            final src = np.findAllElements('content').firstOrNull?.getAttribute('src') ?? '';
            final key = normalizeHref(src);
            if (key.isNotEmpty && label.isNotEmpty) titles.putIfAbsent(key, () => label);
          }
        } catch (_) {}
      }
    }
    return titles;
  }

  static ArchiveFile? findEntry(Archive archive, String target) {
    final clean = target.replaceFirst(RegExp(r'^/+'), '').toLowerCase();
    for (final f in archive.files) {
      if (f.isFile && f.name.toLowerCase() == clean) return f;
    }
    return null;
  }

  static String resolvePath(String baseDir, String href) {
    final clean = href.split('#').first;
    return baseDir.isEmpty || clean.startsWith(baseDir) ? clean : '$baseDir$clean';
  }

  static String normalizeHref(String raw) =>
      Uri.decodeFull(raw.split('#').first.split('/').last).toLowerCase();

  static String? firstText(XmlDocument doc, String localName) {
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.name.local == localName && el.innerText.trim().isNotEmpty) {
        return el.innerText.trim();
      }
    }
    return null;
  }

  static String stripHtmlToParagraphs(String html) {
    var out = html
        .replaceAll(RegExp(r'<head[\s\S]*?</head>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'</(p|div|h[1-6]|li|blockquote|section|br\s*/?)>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"');
    out = out.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return out.trim();
  }
}
