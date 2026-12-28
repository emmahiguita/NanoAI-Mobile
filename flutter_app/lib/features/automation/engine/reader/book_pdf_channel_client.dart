import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../../domain/reader/book_reader_models.dart';

/// Cliente paginado y con caché LRU acotada para libros PDF completos (`dev.nanoai/pdf_text`).
///
/// **QUÉ HACE:**
/// Consulta metadatos/índice (`PDDocumentOutline`), renderiza páginas individuales por
/// demanda, extrae rangos arbitrarios de texto (para Modo Reflow y análisis IA) y busca
/// texto en todo el PDF sin cargar cientos de megabytes en RAM.
///
/// **CÓMO FUNCIONA:**
/// En Android invoca el canal nativo `dev.nanoai/pdf_text`; si no está disponible
/// (Windows/Linux/macOS/iOS), usa `Printing.raster` para renderizado paginado seguro.
/// Mantiene caché LRU máxima de 8 imágenes JPEG y cancela búsquedas al salir.
///
/// **POR QUÉ EXISTE:**
/// Sustituye `file.readAsBytes()` + `PdfPreview` para soportar libros de 500–2000+ páginas.
final class BookPdfChannelClient {
  static const _channel = MethodChannel('dev.nanoai/pdf_text');
  static const int _maxCachedPages = 8;

  final Map<String, Uint8List> _lruPages = <String, Uint8List>{};
  String? _activeSearchId;

  Future<BookMetadata> loadMetadata(String path, String fallbackTitle) async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>('getPdfBookInfo', {'path': path});
      final total = (raw?['totalPages'] as num?)?.toInt() ?? 1;
      final title = raw?['title']?.toString().trim();
      final author = raw?['author']?.toString().trim() ?? '';
      final outline = <BookTocEntry>[];
      final rawOutline = raw?['outline'];
      if (rawOutline is List) {
        for (final row in rawOutline) {
          if (row is! Map) continue;
          final label = row['title']?.toString().trim() ?? '';
          final page = (row['page'] as num?)?.toInt() ?? 0;
          if (label.isNotEmpty && page > 0) {
            outline.add(BookTocEntry(
              title: label,
              page: page,
              level: (row['level'] as num?)?.toInt() ?? 0,
            ));
          }
        }
      }
      return BookMetadata(
        title: (title != null && title.isNotEmpty) ? title : fallbackTitle,
        author: author,
        totalPages: total < 1 ? 1 : total,
        outline: outline,
        isPdf: true,
      );
    } on MissingPluginException {
      final info = await Printing.info();
      if (!info.canRaster) {
        return BookMetadata(title: fallbackTitle, totalPages: 1, isPdf: true);
      }
      final bytes = await File(path).readAsBytes();
      var count = 0;
      await for (final _ in Printing.raster(bytes, dpi: 36)) {
        count++;
        if (count >= 2000) break;
      }
      return BookMetadata(title: fallbackTitle, totalPages: count < 1 ? 1 : count, isPdf: true);
    }
  }

  /// Renderiza una única página (base 0) reutilizando caché LRU acotada a 8 páginas.
  Future<Uint8List?> renderPage(String path, int pageIndex, {int widthPx = 1120}) async {
    final key = '$path|$pageIndex|$widthPx';
    final hit = _lruPages.remove(key);
    if (hit != null) {
      _lruPages[key] = hit;
      return hit;
    }
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('renderPdfPage', {
        'path': path,
        'pageIndex': pageIndex,
        'widthPx': widthPx,
      });
      if (bytes != null && bytes.isNotEmpty) _putCache(key, bytes);
      return bytes;
    } on MissingPluginException {
      final bytes = await File(path).readAsBytes();
      await for (final page in Printing.raster(bytes, pages: [pageIndex], dpi: 144)) {
        final png = await page.toPng();
        _putCache(key, png);
        return png;
      }
      return null;
    }
  }

  /// Extrae texto real (y OCR si aplica) de un rango arbitrario de páginas (base 1).
  Future<Map<int, String>> readTextRange(
    String path, {
    required int startPage,
    required int endPage,
    bool withOcr = false,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>('readPdfRange', {
        'path': path,
        'startPage': startPage,
        'endPage': endPage,
        'withOcr': withOcr,
      }).timeout(const Duration(seconds: 30));
      final out = <int, String>{};
      final rawPages = raw?['pages'];
      if (rawPages is List) {
        for (final row in rawPages) {
          if (row is! Map) continue;
          final page = (row['page'] as num?)?.toInt() ?? 0;
          if (page > 0) out[page] = row['text']?.toString() ?? '';
        }
      }
      return out;
    } on PlatformException {
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// Busca texto en todo el PDF cancelando búsquedas previas obsoletas.
  Future<List<BookSearchHit>> search(String path, String query, {int maxMatches = 35}) async {
    cancelPending();
    final reqId = 'search_${DateTime.now().microsecondsSinceEpoch}';
    _activeSearchId = reqId;
    try {
      final raw = await _channel.invokeListMethod<dynamic>('searchPdfText', {
        'path': path,
        'query': query,
        'startPage': 1,
        'maxMatches': maxMatches,
        'requestId': reqId,
      }).timeout(const Duration(seconds: 25));
      if (raw == null) return const [];
      return [
        for (final row in raw)
          if (row is Map)
            BookSearchHit(
              page: (row['page'] as num?)?.toInt() ?? 1,
              snippet: row['snippet']?.toString() ?? '',
            ),
      ];
    } on Object {
      return const [];
    } finally {
      if (_activeSearchId == reqId) _activeSearchId = null;
    }
  }

  void cancelPending() {
    final id = _activeSearchId;
    if (id != null) {
      unawaited(_channel.invokeMethod<void>('cancel', {'requestId': id}).catchError((_) {}));
      _activeSearchId = null;
    }
  }

  void dispose() {
    cancelPending();
    _lruPages.clear();
  }

  void _putCache(String key, Uint8List value) {
    if (_lruPages.length >= _maxCachedPages) {
      _lruPages.remove(_lruPages.keys.first);
    }
    _lruPages[key] = value;
  }
}
