import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import '../../domain/reader/book_reader_models.dart';

part 'epub_book_toc.part.dart';

/// Capítulo resuelto de un archivo EPUB con contenido bajo demanda y caché liviana.
final class EpubChapterEntry {
  const EpubChapterEntry({required this.href, required this.title, required this.archivePath});
  final String href;
  final String title;
  final String archivePath;
}

/// Lector real de libros `.epub` usando `archive` + `xml` ya presentes en el proyecto.
///
/// **QUÉ HACE:**
/// Abre cualquier EPUB completo, lee `META-INF/container.xml`, interpreta el `.opf`
/// y carga bajo demanda el texto limpio de cada capítulo al navegar (< 145 líneas).
final class EpubBookDocument {
  EpubBookDocument._({
    required this.metadata,
    required this.chapters,
    required Archive archive,
  }) : _archive = archive;

  final BookMetadata metadata;
  final List<EpubChapterEntry> chapters;
  final Archive _archive;
  final Map<int, String> _chapterCache = <int, String>{};

  static Future<EpubBookDocument> open(File file, String fallbackTitle) async {
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes, verify: false);
    final opfPath = _findOpfPath(archive);
    final opfEntry = opfPath != null ? _EpubBookHelpers.findEntry(archive, opfPath) : null;
    if (opfEntry == null) {
      return EpubBookDocument._(
        metadata: BookMetadata(title: fallbackTitle, totalPages: 1),
        chapters: const [],
        archive: archive,
      );
    }

    final opfDir = opfPath!.contains('/') ? opfPath.substring(0, opfPath.lastIndexOf('/') + 1) : '';
    final opfDoc = XmlDocument.parse(utf8.decode(opfEntry.content as List<int>, allowMalformed: true));
    final title = _EpubBookHelpers.firstText(opfDoc, 'title') ?? fallbackTitle;
    final author = _EpubBookHelpers.firstText(opfDoc, 'creator') ?? '';

    final hrefById = <String, String>{};
    String? navHref;
    String? ncxHref;
    for (final item in opfDoc.findAllElements('item')) {
      final id = item.getAttribute('id') ?? '';
      final href = item.getAttribute('href') ?? '';
      final props = item.getAttribute('properties') ?? '';
      final mediaType = item.getAttribute('media-type') ?? '';
      if (id.isNotEmpty && href.isNotEmpty) hrefById[id] = href;
      if (props.contains('nav')) navHref = href;
      if (mediaType.contains('ncx') || href.toLowerCase().endsWith('.ncx')) ncxHref ??= href;
    }

    final spineHrefs = <String>[
      for (final ref in opfDoc.findAllElements('itemref'))
        if (hrefById[ref.getAttribute('idref') ?? ''] != null)
          hrefById[ref.getAttribute('idref') ?? '']!,
    ];

    final tocTitles = _EpubBookHelpers.readTocTitles(archive, opfDir, navHref: navHref, ncxHref: ncxHref);
    final chapters = <EpubChapterEntry>[
      for (var i = 0; i < spineHrefs.length; i++)
        EpubChapterEntry(
          href: spineHrefs[i],
          title: tocTitles[_EpubBookHelpers.normalizeHref(spineHrefs[i])] ?? 'Capítulo ${i + 1}',
          archivePath: _EpubBookHelpers.resolvePath(opfDir, spineHrefs[i]),
        ),
    ];

    return EpubBookDocument._(
      metadata: BookMetadata(
        title: title,
        author: author,
        totalPages: chapters.isEmpty ? 1 : chapters.length,
        outline: [
          for (var i = 0; i < chapters.length; i++)
            BookTocEntry(title: chapters[i].title, page: i + 1),
        ],
      ),
      chapters: chapters,
      archive: archive,
    );
  }

  /// Carga bajo demanda el texto editorial limpio de un capítulo (base 0).
  String readChapterText(int index) {
    if (chapters.isEmpty) return '(Este EPUB no contiene capítulos legibles)';
    final safe = index.clamp(0, chapters.length - 1);
    final cached = _chapterCache[safe];
    if (cached != null) return cached;
    final entry = _EpubBookHelpers.findEntry(_archive, chapters[safe].archivePath);
    if (entry == null) return '(Capítulo no encontrado en el archivo)';
    final html = utf8.decode(entry.content as List<int>, allowMalformed: true);
    final text = _EpubBookHelpers.stripHtmlToParagraphs(html);
    if (_chapterCache.length >= 12) _chapterCache.remove(_chapterCache.keys.first);
    _chapterCache[safe] = text;
    return text;
  }

  /// Busca [query] a lo largo de todos los capítulos del libro.
  List<BookSearchHit> searchAll(String query, {int maxMatches = 40}) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final hits = <BookSearchHit>[];
    for (var i = 0; i < chapters.length && hits.length < maxMatches; i++) {
      final text = readChapterText(i);
      final idx = text.toLowerCase().indexOf(needle);
      if (idx >= 0) {
        final start = (idx - 45).clamp(0, text.length);
        final end = (idx + needle.length + 75).clamp(start, text.length);
        hits.add(BookSearchHit(
          page: i + 1,
          snippet: text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim(),
        ));
      }
    }
    return hits;
  }

  static String? _findOpfPath(Archive archive) {
    final container = _EpubBookHelpers.findEntry(archive, 'META-INF/container.xml');
    if (container == null) {
      return archive.files.where((f) => f.isFile && f.name.endsWith('.opf')).firstOrNull?.name;
    }
    final doc = XmlDocument.parse(utf8.decode(container.content as List<int>, allowMalformed: true));
    return doc.findAllElements('rootfile').firstOrNull?.getAttribute('full-path');
  }
}
