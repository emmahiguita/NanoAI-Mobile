import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'pdf_markdown_widgets_builder.dart';

/// QUÉ HACE:
/// Servicio corporativo para la generación y exportación de informes PDF y Markdown
/// a partir de respuestas, tablas, diagramas y análisis de NanoAI.
///
/// CÓMO FUNCIONA:
/// - Carga las fuentes TrueType locales (`Inter-Regular.ttf` y `JetBrainsMono-Regular.ttf`)
///   para garantizar soporte completo de caracteres en español (tildes, `ñ`, `¿`, `¡`, símbolos).
/// - Delega el parseo estructural de Markdown (tablas, código, citas y jerarquía) a
///   [PdfMarkdownWidgetsBuilder].
///
/// POR QUÉ:
/// Evita errores de glifos en fuentes Type1 por defecto y cumple SRP (< 199 líneas).
class PdfReportService {
  const PdfReportService._();

  /// Genera un informe PDF con estilo técnico y abre el diálogo nativo para compartir o imprimir.
  static Future<void> exportReport({
    required String title,
    required String content,
    required String modelName,
    DateTime? timestamp,
  }) async {
    final pdfBytes = await buildPdfBytes(
      title: title,
      content: content,
      modelName: modelName,
      timestamp: timestamp ?? DateTime.now(),
    );
    final cleanFileName =
        'informe_nanoai_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await Printing.sharePdf(bytes: pdfBytes, filename: cleanFileName);
  }

  /// Exporta el contenido como archivo Markdown (`.md`) en el directorio temporal y lo comparte.
  static Future<void> exportMarkdown({
    required String title,
    required String content,
    required String modelName,
    DateTime? timestamp,
  }) async {
    final dateStr = _formatDate(timestamp ?? DateTime.now());
    final mdBuffer = StringBuffer()
      ..writeln('# $title\n')
      ..writeln('> Generado por **NanoAI** · Modelo: `$modelName` · $dateStr\n')
      ..writeln('---\n')
      ..writeln(content)
      ..writeln('\n---')
      ..writeln(
        '*Generado on-device por NanoAI Engine (llama.cpp). Soberanía local.*',
      );

    final dir = await getTemporaryDirectory();
    final fileName =
        'informe_nanoai_${DateTime.now().millisecondsSinceEpoch}.md';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(mdBuffer.toString(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/markdown', name: fileName)],
        subject: title,
      ),
    );
  }

  /// Construye los bytes del documento PDF con tipografía Unicode embebida y tablas vectoriales.
  static Future<Uint8List> buildPdfBytes({
    required String title,
    required String content,
    required String modelName,
    required DateTime timestamp,
  }) async {
    final interData = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final monoData = await rootBundle.load(
      'assets/fonts/JetBrainsMono-Regular.ttf',
    );
    final interFont = pw.Font.ttf(interData);
    final monoFont = pw.Font.ttf(monoData);

    final doc = pw.Document(
      title: title,
      creator: 'NanoAI Local Engine',
      theme: pw.ThemeData.withFont(
        base: interFont,
        bold: interFont,
        italic: interFont,
        fontFallback: [monoFont],
      ),
    );

    final dateStr = _formatDate(timestamp);
    final widgets = PdfMarkdownWidgetsBuilder.parseContent(content, monoFont);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (_) => _buildHeader(modelName, dateStr),
        footer: _buildFooter,
        build: (_) => [_buildTitleBanner(title), ...widgets],
      ),
    );

    return doc.save();
  }

  static String _formatDate(DateTime ts) =>
      '${ts.day.toString().padLeft(2, '0')}/'
      '${ts.month.toString().padLeft(2, '0')}/'
      '${ts.year} ${ts.hour.toString().padLeft(2, '0')}:'
      '${ts.minute.toString().padLeft(2, '0')}';

  static pw.Widget _buildHeader(String modelName, String dateStr) =>
      pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        margin: const pw.EdgeInsets.only(bottom: 12),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF0A1929), width: 1.5),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(children: [
              pw.Text('NanoAI', style: pw.TextStyle(
                color: const PdfColor.fromInt(0xFF0A1929),
                fontSize: 12, fontWeight: pw.FontWeight.bold,
              )),
              pw.Text(' · Informe Técnico', style: const pw.TextStyle(
                color: PdfColors.grey700, fontSize: 10,
              )),
            ]),
            pw.Text('Modelo: $modelName | $dateStr', style: const pw.TextStyle(
              color: PdfColors.grey700, fontSize: 8.5,
            )),
          ],
        ),
      );

  static pw.Widget _buildFooter(pw.Context context) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 12),
    padding: const pw.EdgeInsets.only(top: 8),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Generado on-device mediante NanoAI Engine. Soberanía local.',
          style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 7.5),
        ),
        pw.Text(
          'Página ${context.pageNumber} de ${context.pagesCount}',
          style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 7.5),
        ),
      ],
    ),
  );

  static pw.Widget _buildTitleBanner(String title) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 12),
    padding: const pw.EdgeInsets.all(12),
    decoration: const pw.BoxDecoration(
      color: PdfColor.fromInt(0xFFF8FAFC),
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
      border: pw.Border.fromBorderSide(
        pw.BorderSide(color: PdfColor.fromInt(0xFFE2E8F0)),
      ),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: pw.TextStyle(
          fontSize: 16, fontWeight: pw.FontWeight.bold,
          color: const PdfColor.fromInt(0xFF0A1929),
        )),
        pw.SizedBox(height: 4),
        pw.Text(
          'Documento estructurado generado automáticamente por el motor de inferencia local.',
          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
        ),
      ],
    ),
  );
}
