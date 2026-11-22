// csv_tsv_parser.dart
//
// QUÉ HACE:
// Parser robusto y rápido de hojas de cálculo CSV / TSV / DSV para el módulo de bases de datos.
//
// CÓMO FUNCIONA:
// - Detecta automáticamente delimitadores (coma, punto y coma, tabulación o pipe).
// - Procesa campos delimitados con comillas y saltos de línea embebidos.
// - Infiere dinámicamente tipos de datos (enteros, decimales, booleanos y texto).
//
// POR QUÉ:
// Permite importar archivos del dispositivo o volcados de shell a `DataTable` de forma fiable (< 180 líneas).

library;

import '../domain/data_models.dart';
import 'tabular_values.dart';

class CsvTsvParser {
  /// Analiza el contenido CSV/TSV y retorna un [DataTable] estructurado.
  static DataTable parse({
    required String name,
    required String rawContent,
    String? explicitDelimiter,
  }) {
    if (rawContent.trim().isEmpty) {
      return DataTable(name: name, columns: [], rows: []);
    }

    final delimiter = explicitDelimiter ?? _detectDelimiter(rawContent);
    final rawLines = _splitCsvLines(
      rawContent.replaceFirst(RegExp(r'^\uFEFF'), ''),
    );
    if (rawLines.isEmpty) return DataTable(name: name, columns: [], rows: []);

    final headerTokens = _tokenizeLine(rawLines.first, delimiter);
    final fields = [
      for (final line in rawLines.skip(1)) _tokenizeLine(line, delimiter),
    ];
    var width = headerTokens.length;
    for (final row in fields) {
      if (row.length > width) width = row.length;
    }
    if (width * fields.length > 2000000) {
      throw const FormatException(
        'La tabla es demasiado grande. Divide el archivo en tablas más pequeñas.',
      );
    }
    final columns = TabularValues.headers(
      List.generate(
        width,
        (index) => index < headerTokens.length ? headerTokens[index] : '',
      ),
    );
    final rows = [
      for (final row in fields)
        List<dynamic>.generate(
          width,
          (index) =>
              index < row.length ? TabularValues.parse(row[index]) : null,
        ),
    ];

    return DataTable(
      name: name,
      columns: columns,
      rows: rows,
      columnTypes: TabularValues.types(columns, rows),
    );
  }

  static String _detectDelimiter(String content) {
    final firstLine = content
        .split(RegExp(r'\r?\n'))
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    int comma = 0, tab = 0, semi = 0, pipe = 0;
    bool inQuotes = false;
    for (int i = 0; i < firstLine.length; i++) {
      final ch = firstLine[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (!inQuotes) {
        if (ch == ',') comma++;
        if (ch == '\t') tab++;
        if (ch == ';') semi++;
        if (ch == '|') pipe++;
      }
    }
    if (tab > comma && tab > semi) return '\t';
    if (semi > comma && semi > pipe) return ';';
    if (pipe > comma) return '|';
    return ',';
  }

  static List<String> _splitCsvLines(String content) {
    final lines = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < content.length; i++) {
      final char = content[i];
      if (char == '"') {
        if (i + 1 < content.length && content[i + 1] == '"') {
          buffer.write('""');
          i++;
        } else {
          inQuotes = !inQuotes;
          buffer.write(char);
        }
      } else if ((char == '\n' || char == '\r') && !inQuotes) {
        if (char == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
          i++;
        }
        lines.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    if (buffer.isNotEmpty) lines.add(buffer.toString());
    return lines;
  }

  static List<String> _tokenizeLine(String line, String delimiter) {
    final tokens = <String>[];
    final current = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (line.startsWith(delimiter, i) && !inQuotes) {
        tokens.add(current.toString());
        current.clear();
        i += delimiter.length - 1;
      } else {
        current.write(char);
      }
    }
    tokens.add(current.toString());
    return tokens;
  }
}
