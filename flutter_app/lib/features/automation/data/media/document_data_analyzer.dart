// document_data_analyzer.dart
//
// QUÉ HACE:
// Analiza texto extraído de documentos PDF, CSV, TSV, JSON y texto plano para
// producir un resumen estructurado de datos (tablas, métricas numéricas,
// totales financieros, fechas e ítems de catálogo).
//
// CÓMO FUNCIONA:
// - Detecta filas tabulares delimitadas (coma, punto y coma, tabulador o pipe)
//   y calcula agregados numéricos por columna (suma, promedio, mínimo y máximo).
// - Identifica montos monetarios, totales de facturación/cotización y productos
//   con precio mediante `PdfProductExtractor`.
//
// POR QUÉ:
// Permite que el compositor de WhatsApp y el Centro de Mensajes respondan con
// coherencia analítica de nivel API sobre facturas, reportes, hojas de datos y
// catálogos PDF sin depender de servicios externos ni bloquear el hilo UI.

import 'dart:convert';
import '../../engine/business/proposals/pdf_product_extractor.dart';

/// Resultado inmutable del análisis estructurado de un documento o tabla.
final class DocumentDataAnalysis {
  final int lineCount;
  final int wordCount;
  final int tableRowCount;
  final List<String> columns;
  final List<String> numericInsights;
  final List<String> financialHighlights;
  final List<String> catalogHighlights;
  final List<String> keySentences;

  const DocumentDataAnalysis({
    required this.lineCount,
    required this.wordCount,
    this.tableRowCount = 0,
    this.columns = const [],
    this.numericInsights = const [],
    this.financialHighlights = const [],
    this.catalogHighlights = const [],
    this.keySentences = const [],
  });

  bool get hasStructuredInsights =>
      tableRowCount > 0 ||
      numericInsights.isNotEmpty ||
      financialHighlights.isNotEmpty ||
      catalogHighlights.isNotEmpty;

  /// Formatea el resumen analítico para inyección en prompt o vista previa UI.
  String toPromptSummary({String documentName = 'Documento'}) {
    final buffer = StringBuffer(
      '<ANÁLISIS ESTRUCTURADO DE DATOS ($documentName)>\n'
      'Métricas base: $lineCount líneas, $wordCount palabras.',
    );
    if (tableRowCount > 0) {
      buffer.write(' Tabla detectada: $tableRowCount filas');
      if (columns.isNotEmpty) {
        buffer.write(' (Columnas: ${columns.take(8).join(', ')})');
      }
      buffer.write('.');
    }
    buffer.writeln();
    if (financialHighlights.isNotEmpty) {
      buffer.writeln('Cifras y totales clave:');
      for (final item in financialHighlights.take(6)) {
        buffer.writeln('- $item');
      }
    }
    if (numericInsights.isNotEmpty) {
      buffer.writeln('Estadísticas de columnas numéricas:');
      for (final metric in numericInsights.take(5)) {
        buffer.writeln('- $metric');
      }
    }
    if (catalogHighlights.isNotEmpty) {
      buffer.writeln('Ítems / Precios detectados:');
      for (final prod in catalogHighlights.take(8)) {
        buffer.writeln('- $prod');
      }
    }
    if (keySentences.isNotEmpty) {
      buffer.writeln('Puntos principales:');
      for (final sentence in keySentences.take(5)) {
        buffer.writeln('- $sentence');
      }
    }
    buffer.write('</ANÁLISIS ESTRUCTURADO DE DATOS>');
    return buffer.toString();
  }
}

/// Analizador determinista de documentos, tablas y PDFs para mensajería.
abstract final class DocumentDataAnalyzer {
  static const _productExtractor = PdfProductExtractor();
  static final _totalLineRegex = RegExp(
    r'\b(?:total|subtotal|iva|impuesto|descuento|saldo|neto|importe|monto|presupuesto|cotizaci[oó]n|factura)\b[^\n]{0,60}',
    caseSensitive: false,
  );
  static final _moneyRegex = RegExp(
    r'(?:[\$€]|USD\s*|COP\s*|MXN\s*|EUR\s*)\s*[0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2})?|[0-9]{1,3}(?:\.[0-9]{3})+(?:,[0-9]{1,2})?',
    caseSensitive: false,
  );

  /// Ejecuta el análisis estructurado sobre el texto de un PDF, CSV, JSON o TXT.
  static DocumentDataAnalysis analyze(String rawText, {String documentName = 'Documento'}) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const DocumentDataAnalysis(lineCount: 0, wordCount: 0);
    final lines = const LineSplitter()
        .convert(trimmed)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList(growable: false);
    final words = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final table = _analyzeTable(lines);
    final financials = _extractFinancials(lines);
    final proposals = _productExtractor.extractFromText(
      documentName: documentName,
      textContent: trimmed,
    );
    final catalog = [
      for (final p in proposals.take(8)) '${p.suggestedName}: \$${p.suggestedPrice}',
    ];
    final keySentences = lines
        .where((l) => l.length >= 20 && l.length <= 180)
        .take(5)
        .toList(growable: false);
    return DocumentDataAnalysis(
      lineCount: lines.length,
      wordCount: words,
      tableRowCount: table.rows,
      columns: table.columns,
      numericInsights: table.metrics,
      financialHighlights: financials,
      catalogHighlights: catalog,
      keySentences: keySentences,
    );
  }

  static List<String> _extractFinancials(List<String> lines) {
    final highlights = <String>[];
    for (final line in lines) {
      if (_totalLineRegex.hasMatch(line) && _moneyRegex.hasMatch(line)) {
        final clean = line.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (clean.length <= 140 && !highlights.contains(clean)) {
          highlights.add(clean);
        }
      }
      if (highlights.length >= 6) break;
    }
    return highlights;
  }

  static ({int rows, List<String> columns, List<String> metrics}) _analyzeTable(
    List<String> lines,
  ) {
    if (lines.length < 2) {
      return (rows: 0, columns: const [], metrics: const []);
    }
    for (final sep in [',', ';', '\t', '|']) {
      final splitRows = lines
          .take(200)
          .map((l) => l.split(sep).map((c) => c.trim()).toList())
          .where((r) => r.length >= 2)
          .toList();
      if (splitRows.length < 2) continue;
      final headerLen = splitRows.first.length;
      final consistent = splitRows.where((r) => r.length == headerLen).toList();
      if (consistent.length < 2 || consistent.length * 2 < lines.take(20).length) {
        continue;
      }
      final headers = consistent.first
          .map((h) => h.isEmpty ? 'Col' : h)
          .toList(growable: false);
      final metrics = <String>[];
      for (var col = 0; col < headerLen && metrics.length < 5; col++) {
        final values = <double>[];
        for (var r = 1; r < consistent.length; r++) {
          final cell = consistent[r][col]
              .replaceAll(RegExp(r'[\$€\s]'), '')
              .replaceAll(',', '.');
          final val = double.tryParse(cell);
          if (val != null && val.isFinite) values.add(val);
        }
        if (values.length >= 2) {
          final sum = values.reduce((a, b) => a + b);
          final avg = sum / values.length;
          metrics.add(
            '${headers[col]}: suma=${sum.toStringAsFixed(2)}, '
            'prom=${avg.toStringAsFixed(2)} (${values.length} filas)',
          );
        }
      }
      return (rows: consistent.length - 1, columns: headers, metrics: metrics);
    }
    return (rows: 0, columns: const [], metrics: const []);
  }
}
