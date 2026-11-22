import 'package:flutter/widgets.dart';

/// Bloque semántico extraído de un documento Markdown generado por IA.
///
/// Conecta la salida cruda de cualquier modelo (local o remoto) con
/// `AdaptiveMarkdownRenderer`, separando bloques de texto general y tablas
/// estructuradas para decidir su presentación según el ancho disponible.
sealed class MarkdownBlock {
  const MarkdownBlock();
}

/// Bloque de Markdown estándar (párrafos, encabezados, listas, citas, código inline).
final class MarkdownTextBlock extends MarkdownBlock {
  const MarkdownTextBlock(this.content);

  final String content;
}

/// Bloque de código cercado (` ```lang ... ``` `) con lenguaje opcional.
final class MarkdownCodeBlock extends MarkdownBlock {
  const MarkdownCodeBlock({required this.code, this.language = ''});

  final String code;
  final String language;
}

/// Bloque de tabla estructurada extraído de sintaxis GFM (`|...|`).
///
/// Conserva todos los encabezados, filas y alineaciones originales para que
/// `AdaptiveMarkdownTable` pueda transformarla en secciones verticales en
/// pantallas compactas o en una tabla distribuida en pantallas amplias.
final class MarkdownTableBlock extends MarkdownBlock {
  const MarkdownTableBlock({
    required this.headers,
    required this.rows,
    required this.alignments,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final List<TextAlign> alignments;

  int get columnCount => headers.length;

  /// Longitud de la palabra individual más larga en la columna [col].
  ///
  /// Garantiza que ninguna columna reciba un ancho menor que su palabra más
  /// larga, evitando cortes a mitad de palabra («correctam-ente»).
  int maxWordLengthInColumn(int col) {
    var maxLen = col < headers.length ? _longestWord(headers[col]) : 0;
    for (final row in rows) {
      if (col < row.length) {
        final w = _longestWord(row[col]);
        if (w > maxLen) maxLen = w;
      }
    }
    return maxLen;
  }

  /// Longitud máxima total de texto en una celda de la columna [col].
  int maxCellLengthInColumn(int col) {
    var maxLen = col < headers.length ? cleanCellText(headers[col]).length : 0;
    for (final row in rows) {
      if (col < row.length) {
        final len = cleanCellText(row[col]).length;
        if (len > maxLen) maxLen = len;
      }
    }
    return maxLen;
  }

  /// Ancho mínimo legible (en dp) para mostrar la tabla horizontalmente
  /// sin fragmentar palabras ni comprimir oraciones en columnas estrechas.
  double estimateMinimumReadableWidth(double textScale) {
    if (columnCount == 0) return 0;
    final scale = textScale.clamp(0.85, 2.2);
    var total = 0.0;
    for (var c = 0; c < columnCount; c++) {
      total += minimumColumnWidth(c, scale);
    }
    return total;
  }

  /// Ancho mínimo legible para la columna [col] a la escala tipográfica [scale].
  double minimumColumnWidth(int col, double scale) {
    final maxWord = maxWordLengthInColumn(col);
    final maxCell = maxCellLengthInColumn(col);
    final wordWidth = (maxWord * 8.6 + 28.0) * scale;
    final proseFloor = maxCell > 28
        ? 176.0 * scale
        : (maxCell > 14 ? 136.0 * scale : 96.0 * scale);
    return wordWidth > proseFloor ? wordWidth : proseFloor;
  }

  static int _longestWord(String raw) {
    final clean = cleanCellText(raw);
    var best = 0;
    for (final part in clean.split(RegExp(r'\s+'))) {
      if (part.length > best) best = part.length;
    }
    return best;
  }

  /// Limpia etiquetas `<br>` y marcadores Markdown básicos para medición y cabeceras.
  static String cleanCellText(String raw) {
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'(\*\*|__|~~|`)'), '')
        .trim();
  }
}
