// attachment_document_evidence_reader.dart
//
// QUÉ HACE:
// Extrae texto y análisis estructurado de datos desde adjuntos de tipo documento
// (PDF, CSV, TSV, JSON, TXT, Markdown) para alimentar el contexto conversacional.
//
// CÓMO FUNCIONA:
// - Identifica PDFs por MIME o extensión `.pdf`, extrayendo páginas por el canal
//   nativo y enriqueciéndolas con `DocumentDataAnalyzer`.
// - Lee archivos de datos estructurados y texto plano locales de hasta 64 KB,
//   generando resúmenes de filas, columnas, totales y contenido.
//
// POR QUÉ:
// Mantiene `AttachmentContentReader` por debajo de 200 líneas y permite que Nano
// analice tanto PDFs como hojas de datos y documentos adjuntos en WhatsApp.

import 'dart:convert';
import 'dart:io';
import '../../domain/incoming_attachment.dart';
import '../../engine/intelligence/ooxml_document_reader.dart';
import 'attachment_content_reader.dart';
import 'document_data_analyzer.dart';

/// Lector especializado de evidencia documental y análisis de datos para turnos.
abstract final class AttachmentDocumentEvidenceReader {
  static const _textExtensions = {
    '.csv',
    '.tsv',
    '.txt',
    '.json',
    '.md',
    '.xml',
    '.yaml',
    '.yml',
    '.log',
  };

  static bool isPdfAttachment(IncomingAttachment attachment, String path) {
    final mime = attachment.mimeType.split(';').first.trim().toLowerCase();
    return mime == 'application/pdf' ||
        mime == 'application/x-pdf' ||
        path.toLowerCase().endsWith('.pdf');
  }

  static bool isTextOrDataDocument(IncomingAttachment attachment, String path) {
    final mime = attachment.mimeType.split(';').first.trim().toLowerCase();
    final lowerPath = path.toLowerCase();
    if (mime.startsWith('text/') ||
        mime == 'application/json' ||
        mime == 'application/csv' ||
        mime == 'application/vnd.ms-excel') {
      return true;
    }
    return _textExtensions.any(lowerPath.endsWith);
  }

  /// Procesa un documento adjunto (PDF o archivo de datos/texto) y retorna su evidencia.
  static Future<AttachmentReadEvidence> readDocument({
    required IncomingAttachment attachment,
    required File file,
    required String path,
    required bool allowCloud,
    required Future<Map<String, dynamic>> Function(
      String path, {
      required bool image,
    })
    localDocument,
    required CloudFileReader cloud,
  }) async {
    final fileName = path.split(RegExp(r'[/\\]')).last;
    if (isPdfAttachment(attachment, path)) {
      final raw = await localDocument(path, image: false);
      final pages = (raw['pages'] as List? ?? const [])
          .whereType<Map>()
          .toList();
      final lines = [
        for (final page in pages)
          if ('${page['text'] ?? ''}'.trim().isNotEmpty)
            'Página ${page['page']}${page['ocr'] == true ? ' (OCR)' : ''}: ${page['text']}',
      ];
      if (lines.isEmpty && allowCloud) {
        final remote = await cloud(file, 'application/pdf', allowed: true);
        if (remote != null) {
          final analysis = DocumentDataAnalyzer.analyze(
            remote,
            documentName: fileName,
          );
          final summary = analysis.hasStructuredInsights
              ? '\n${analysis.toPromptSummary(documentName: fileName)}'
              : '';
          return AttachmentReadEvidence(
            'Lectura del PDF ($fileName) con Gemini configurado:\n$remote$summary',
          );
        }
      }
      if (lines.isEmpty) {
        return const AttachmentReadEvidence(
          'PDF sin texto legible en las páginas procesadas.',
          available: false,
        );
      }
      final joined = lines.join('\n');
      final analysis = DocumentDataAnalyzer.analyze(
        joined,
        documentName: fileName,
      );
      final dataBlock = analysis.hasStructuredInsights
          ? '\n${analysis.toPromptSummary(documentName: fileName)}'
          : '';
      return AttachmentReadEvidence(
        'PDF ($fileName): procesadas ${pages.length} de ${raw['totalPages']} páginas; '
        '${raw['partial'] == true ? 'lectura parcial' : 'páginas procesadas'}; '
        'no supongas contenido omitido.$dataBlock\n$joined',
      );
    }

    if (OoxmlDocumentReader.isOoxmlPath(path)) {
      try {
        final content = (await const OoxmlDocumentReader().extractText(path)).trim();
        if (content.isNotEmpty) {
          final analysis = DocumentDataAnalyzer.analyze(content, documentName: fileName);
          final excerpt = content.length > 3500 ? '${content.substring(0, 3500)}\n[Extracto truncado]' : content;
          return AttachmentReadEvidence(
            'Documento Office ($fileName):\n${analysis.toPromptSummary(documentName: fileName)}\nContenido:\n$excerpt',
          );
        }
      } catch (_) {}
    }

    if (isTextOrDataDocument(attachment, path)) {
      try {
        final bytes = await file.openRead(0, 65536).fold<List<int>>(
          <int>[],
          (acc, chunk) => acc..addAll(chunk),
        );
        final content = utf8.decode(bytes, allowMalformed: true).trim();
        if (content.isEmpty) {
          return const AttachmentReadEvidence(
            'Documento de texto o datos vacío.',
            available: false,
          );
        }
        final analysis = DocumentDataAnalyzer.analyze(
          content,
          documentName: fileName,
        );
        final excerpt = content.length > 3500
            ? '${content.substring(0, 3500)}\n[Extracto truncado]'
            : content;
        return AttachmentReadEvidence(
          'Documento de datos/texto ($fileName):\n'
          '${analysis.toPromptSummary(documentName: fileName)}\n'
          'Contenido:\n$excerpt',
        );
      } catch (_) {
        return const AttachmentReadEvidence(
          'No se pudo decodificar el documento de datos adjunto.',
          available: false,
        );
      }
    }

    return const AttachmentReadEvidence(
      'Documento recibido con formato sin lector integrado.',
      available: false,
    );
  }
}
