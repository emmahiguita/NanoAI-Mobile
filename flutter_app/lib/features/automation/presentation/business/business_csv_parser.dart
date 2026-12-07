// business_csv_parser.dart
//
// QUÉ HACE:
// Parsea texto delimitado CSV y TSV en una matriz tabular normalizada con ancho uniforme.
//
// CÓMO FUNCIONA:
// - Detecta automáticamente delimitadores (tabulador, punto y coma o coma) respetando comillas.
// - Rellena filas cortas con cadenas vacías para evitar `AssertionError` al renderizar `Table`.
//
// POR QUÉ:
// Separa la lógica pura de parseo del widget visual `BusinessDocumentCsvViewer` (< 55 líneas).

import 'dart:convert';

/// Parsea contenido CSV/TSV respetando comillas y normalizando el número de columnas.
List<List<String>> parseDelimitedTable(String raw, String ext) {
  final delimiter = ext.toLowerCase() == 'tsv'
      ? '\t'
      : (raw.contains(';') && !raw.contains(',') ? ';' : ',');
  final rows = <List<String>>[];
  var maxCols = 0;
  for (final line in const LineSplitter().convert(raw)) {
    if (line.trim().isEmpty) continue;
    final cells = <String>[];
    var inQuotes = false;
    final sb = StringBuffer();
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') {
        inQuotes = !inQuotes;
      } else if (c == delimiter && !inQuotes) {
        cells.add(sb.toString().trim());
        sb.clear();
      } else {
        sb.write(c);
      }
    }
    cells.add(sb.toString().trim());
    if (cells.length > maxCols) maxCols = cells.length;
    rows.add(cells);
  }
  for (final row in rows) {
    while (row.length < maxCols) {
      row.add('');
    }
  }
  return rows;
}
