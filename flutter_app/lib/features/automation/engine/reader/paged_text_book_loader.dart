import 'dart:convert';
import 'dart:io';
import '../../domain/reader/book_reader_models.dart';
import '../intelligence/ooxml_document_reader.dart';

/// Cargador paginado y sin truncamiento de 512 KB para libros `.txt`, `.md`, `.docx`, `.html` o código.
///
/// **QUÉ HACE:**
/// Carga archivos completos de texto o DOCX, detecta encabezados/capítulos (`#`, `##`,
/// `CAPÍTULO ...`) y los segmenta en páginas editoriales cómodas (~5.500 caracteres alineados
/// a fin de párrafo) para leer libros de varios megabytes sin congelar la UI.
///
/// **CÓMO FUNCIONA:**
/// Evita dibujar millones de caracteres dentro de un único widget `SelectableText` y
/// permite salto directo por capítulos, paginación fluida y búsqueda global.
///
/// **POR QUÉ EXISTE:**
/// Resuelve el truncamiento a `512 KB` de `BusinessDocumentPreviewViewer` (< 170 líneas).
final class PagedTextBookDocument {
  PagedTextBookDocument._({required this.metadata, required this.pages});

  static const int _targetPageChars = 5500;
  final BookMetadata metadata;
  final List<String> pages;

  static Future<PagedTextBookDocument> open(File file, String fallbackTitle) async {
    final lower = file.path.toLowerCase();
    String fullText;
    if (OoxmlDocumentReader.isOoxmlPath(file.path)) {
      fullText = await const OoxmlDocumentReader().extractText(file.path);
    } else {
      final bytes = await file.readAsBytes();
      fullText = utf8.decode(bytes, allowMalformed: true);
      if (lower.endsWith('.html') || lower.endsWith('.htm')) {
        fullText = _stripHtml(fullText);
      }
    }

    final trimmed = fullText.trim();
    if (trimmed.isEmpty) {
      return PagedTextBookDocument._(
        metadata: BookMetadata(title: fallbackTitle, totalPages: 1),
        pages: const ['(El documento no contiene texto legible)'],
      );
    }

    final pages = <String>[];
    final outline = <BookTocEntry>[];
    final headingRx = RegExp(r'^(#{1,3}\s+.+|CAP[ÍI]TULO\s+[\dIVXLCM]+.*|CHAPTER\s+[\dIVXLCM]+.*)$', caseSensitive: false);
    final paragraphs = trimmed.split(RegExp(r'\r?\n\s*\r?\n'));
    final current = StringBuffer();

    void flushPage() {
      final text = current.toString().trim();
      if (text.isNotEmpty) pages.add(text);
      current.clear();
    }

    for (final rawPara in paragraphs) {
      final para = rawPara.trim();
      if (para.isEmpty) continue;
      final firstLine = para.split('\n').first.trim();
      final isHeading = headingRx.hasMatch(firstLine);
      if (isHeading && current.length > 600) flushPage();

      if (current.isNotEmpty) current.write('\n\n');
      final targetPage = pages.length + 1;
      if (isHeading) {
        final cleanTitle = firstLine.replaceFirst(RegExp(r'^#+\s*'), '').trim();
        outline.add(BookTocEntry(
          title: cleanTitle,
          page: targetPage,
          level: firstLine.startsWith('##') ? 1 : 0,
        ));
      }

      if (para.length > _targetPageChars && current.isEmpty) {
        for (var i = 0; i < para.length; i += _targetPageChars) {
          final end = (i + _targetPageChars).clamp(i, para.length);
          pages.add(para.substring(i, end));
        }
        continue;
      }

      current.write(para);
      if (current.length >= _targetPageChars) flushPage();
    }
    flushPage();

    if (pages.isEmpty) pages.add(trimmed);
    return PagedTextBookDocument._(
      metadata: BookMetadata(title: fallbackTitle, totalPages: pages.length, outline: outline),
      pages: pages,
    );
  }

  /// Busca [query] a lo largo de todas las páginas del libro de texto.
  List<BookSearchHit> searchAll(String query, {int maxMatches = 40}) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final hits = <BookSearchHit>[];
    for (var i = 0; i < pages.length && hits.length < maxMatches; i++) {
      final text = pages[i];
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

  static String _stripHtml(String raw) => raw
      .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
      .replaceAll(RegExp(r'</(p|div|h[1-6]|li|br\s*/?)>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n');
}
