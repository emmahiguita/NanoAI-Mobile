// pdf_text_extraction_service.dart
//
// QUÉ HACE:
// Puente Dart hacia `dev.nanoai/pdf_text` para extraer texto y OCR acotado desde PDFs locales.
//
// CÓMO FUNCIONA:
// - Envía un `requestId` único y aplica un timeout en Dart (25 s) con cancelación nativa
//   (`cancel`) si la lectura excede el tiempo límite.
//
// POR QUÉ:
// Evita `Future` colgados indefinidamente y coordina la cancelación con `PdfTextExtractionChannelHandler` (< 115 líneas).

import 'dart:async';
import 'package:flutter/services.dart';

final class ExtractedPdfPage {
  const ExtractedPdfPage({
    required this.page,
    required this.text,
    this.ocr = false,
  });

  final int page;
  final String text;
  final bool ocr;
}

final class ExtractedPdfDocument {
  const ExtractedPdfDocument({
    required this.pages,
    required this.totalPages,
    required this.partial,
  });

  final List<ExtractedPdfPage> pages;
  final int totalPages;
  final bool partial;
}

/// Puente local de lectura. No persiste texto ni autoriza productos por sí solo.
final class PdfTextExtractionService {
  const PdfTextExtractionService();

  static const _channel = MethodChannel('dev.nanoai/pdf_text');
  static const _timeout = Duration(seconds: 25);

  static String _newRequestId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  static void _cancelNative(String requestId) {
    unawaited(
      _channel
          .invokeMethod<void>('cancel', {'requestId': requestId})
          .catchError((_) {}),
    );
  }

  Future<List<ExtractedPdfPage>> extractPages(String path) async {
    final requestId = _newRequestId('extract');
    try {
      final rows = await _channel
          .invokeListMethod<dynamic>('extractPages', {
            'path': path,
            'requestId': requestId,
          })
          .timeout(_timeout);
      if (rows == null) return const [];
      return [
        for (final row in rows)
          if (row is Map)
            ExtractedPdfPage(
              page: (row['page'] as num?)?.toInt() ?? 0,
              text: row['text']?.toString() ?? '',
            ),
      ];
    } on TimeoutException {
      _cancelNative(requestId);
      rethrow;
    }
  }

  /// Lee texto real y hace OCR solo en páginas PDF sin capa de texto.
  /// El lector Android limita el trabajo a 8 páginas, 100k caracteres y 15 s.
  Future<ExtractedPdfDocument> readMessagePdf(String path) async {
    final requestId = _newRequestId('read');
    try {
      final result = await _channel
          .invokeMapMethod<dynamic, dynamic>('readMessagePdf', {
            'path': path,
            'requestId': requestId,
          })
          .timeout(_timeout);
      final rawPages = result?['pages'];
      final pages = <ExtractedPdfPage>[];
      if (rawPages is List) {
        for (final row in rawPages) {
          if (row is! Map) continue;
          pages.add(
            ExtractedPdfPage(
              page: (row['page'] as num?)?.toInt() ?? 0,
              text: row['text']?.toString() ?? '',
              ocr: row['ocr'] == true,
            ),
          );
        }
      }
      return ExtractedPdfDocument(
        pages: pages,
        totalPages: (result?['totalPages'] as num?)?.toInt() ?? pages.length,
        partial: result?['partial'] == true,
      );
    } on TimeoutException {
      _cancelNative(requestId);
      rethrow;
    }
  }
}
