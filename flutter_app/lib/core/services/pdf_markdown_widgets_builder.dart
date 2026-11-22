import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// QUÉ HACE:
/// Parsea texto Markdown (encabezados `#`/`##`/`###`, listas, citas `>`, bloques de
/// código ```` ``` ```` y tablas `| col |`) y construye widgets `package:pdf` listos
/// para imprimirse dentro de un documento `pw.MultiPage`.
///
/// CÓMO FUNCIONA:
/// - Recorre línea por línea acumulando bloques de código o filas de tabla Markdown
///   y vaciándolos (`flushTable`) al cambiar de contexto.
/// - Provee también [buildPageHeader], [buildPageFooter] y [buildTitleBanner] con
///   tipografía embebida (`Inter`) para soportar tildes, `ñ` y símbolos UTF-8.
///
/// POR QUÉ:
/// Separa la transformación sintáctica y maquetación visual del servicio de E/S
/// `PdfReportService`, cumpliendo SRP y el límite estricto de < 199 líneas.
abstract final class PdfMarkdownWidgetsBuilder {
  /// Convierte un documento Markdown completo en una lista de bloques [pw.Widget].
  static List<pw.Widget> parseContent(String content, pw.Font monoFont) {
    final lines = content.split('\n');
    final widgets = <pw.Widget>[];
    var inCodeBlock = false;
    final codeBlockLines = <String>[];
    final tableLines = <List<String>>[];

    void flushTable() {
      if (tableLines.isEmpty) return;
      final data = List<List<String>>.from(tableLines);
      widgets.add(_buildTable(data));
      tableLines.clear();
    }

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('```')) {
        flushTable();
        if (inCodeBlock) {
          widgets.add(_buildCodeBlock(codeBlockLines.join('\n'), monoFont));
          codeBlockLines.clear();
          inCodeBlock = false;
        } else {
          inCodeBlock = true;
        }
        continue;
      }
      if (inCodeBlock) {
        codeBlockLines.add(line);
        continue;
      }
      if (trimmed.startsWith('|') && trimmed.endsWith('|')) {
        if (RegExp(r'^\|[\s\-:|]+\|$').hasMatch(trimmed)) continue;
        final cells = trimmed
            .split('|')
            .map((c) => c.trim())
            .where((c) => c.isNotEmpty)
            .toList();
        if (cells.isNotEmpty) {
          tableLines.add(cells);
          continue;
        }
      } else {
        flushTable();
      }
      final block = _parseLineBlock(trimmed);
      if (block != null) widgets.add(block);
    }
    flushTable();
    return widgets;
  }

  /// Construye una tabla vectorial con encabezado azul oscuro y filas cebradas.
  static pw.Widget _buildTable(List<List<String>> data) => pw.Container(
    margin: const pw.EdgeInsets.symmetric(vertical: 8),
    child: pw.TableHelper.fromTextArray(
      headers: data.isNotEmpty ? data.first : null,
      data: data.length > 1 ? data.sublist(1) : const [],
      headerStyle: pw.TextStyle(
        color: PdfColors.white,
        fontWeight: pw.FontWeight.bold,
        fontSize: 9,
      ),
      headerDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF0A1929),
      ),
      rowDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFF8FAFC),
      ),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.white),
      cellStyle: const pw.TextStyle(fontSize: 8.5, color: PdfColors.black),
      cellAlignment: pw.Alignment.centerLeft,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
    ),
  );

  /// Construye un bloque de código o diagrama con fuente monoespaciada embebida.
  static pw.Widget _buildCodeBlock(String code, pw.Font monoFont) =>
      pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
        padding: const pw.EdgeInsets.all(10),
        decoration: const pw.BoxDecoration(
          color: PdfColor.fromInt(0xFF040E1A),
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
          border: pw.Border.fromBorderSide(
            pw.BorderSide(color: PdfColor.fromInt(0xFF0099CC), width: 0.5),
          ),
        ),
        child: pw.Text(
          code,
          style: pw.TextStyle(
            color: const PdfColor.fromInt(0xFF21F2B2),
            font: monoFont,
            fontSize: 8,
            lineSpacing: 1.2,
          ),
        ),
      );

  /// Clasifica una línea individual en encabezado, viñeta, cita o párrafo.
  static pw.Widget? _parseLineBlock(String trimmed) {
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('# ')) {
      return _heading(trimmed.substring(2), 16, 0xFF0A1929, 14, 4);
    }
    if (trimmed.startsWith('## ')) {
      return _heading(trimmed.substring(3), 13, 0xFF005588, 10, 3);
    }
    if (trimmed.startsWith('### ')) {
      return _heading(trimmed.substring(4), 11, 0xFF0077AA, 8, 2);
    }
    if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(left: 8, top: 2, bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('• ', style: const pw.TextStyle(
              color: PdfColor.fromInt(0xFF0099CC), fontSize: 10,
            )),
            pw.Expanded(child: pw.Text(
              trimmed.substring(2),
              style: const pw.TextStyle(
                fontSize: 9.5, color: PdfColors.black, lineSpacing: 1.3,
              ),
            )),
          ],
        ),
      );
    }
    if (trimmed.startsWith('> ')) {
      return pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 4),
        padding: const pw.EdgeInsets.fromLTRB(10, 6, 8, 6),
        decoration: const pw.BoxDecoration(
          color: PdfColor.fromInt(0xFFF1F5F9),
          border: pw.Border(
            left: pw.BorderSide(color: PdfColor.fromInt(0xFF0099CC), width: 3),
          ),
        ),
        child: pw.Text(trimmed.substring(2), style: pw.TextStyle(
          fontSize: 9, fontStyle: pw.FontStyle.italic, color: PdfColors.grey800,
        )),
      );
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Text(trimmed, style: const pw.TextStyle(
        fontSize: 9.5, color: PdfColors.black, lineSpacing: 1.3,
      )),
    );
  }

  static pw.Widget _heading(String text, double size, int colorHex, double top, double bottom) =>
      pw.Padding(
        padding: pw.EdgeInsets.only(top: top, bottom: bottom),
        child: pw.Text(text, style: pw.TextStyle(
          color: PdfColor.fromInt(colorHex),
          fontSize: size, fontWeight: pw.FontWeight.bold,
        )),
      );
}
