import 'dart:convert';

import '../domain/data_models.dart';
import 'tabular_values.dart';

/// Vista previa reproducible sobre una tabla local, antes de guardar cambios.
final class TableCleanup {
  final DataTable table;
  final int trimmedCells;
  final int emptyRows;
  final int duplicateRows;

  const TableCleanup._(
    this.table,
    this.trimmedCells,
    this.emptyRows,
    this.duplicateRows,
  );

  bool get hasChanges => trimmedCells + emptyRows + duplicateRows > 0;

  /// Recorta espacios exteriores, quita filas vacías y conserva la primera
  /// aparición de cada fila idéntica, manteniendo los tipos de sus datos.
  factory TableCleanup.preview(DataTable input) {
    final rows = <List<dynamic>>[];
    final seen = <String>{};
    var trimmedCells = 0;
    var emptyRows = 0;
    var duplicateRows = 0;
    for (final row in input.rows) {
      final cleaned = List<dynamic>.generate(input.columnCount, (index) {
        final value = index < row.length ? row[index] : null;
        if (value is! String) return value;
        final clean = value.trim();
        if (clean != value) trimmedCells++;
        return clean.isEmpty ? null : clean;
      });
      if (cleaned.every((cell) => cell == null)) {
        emptyRows++;
      } else if (!seen.add(jsonEncode(cleaned))) {
        duplicateRows++;
      } else {
        rows.add(cleaned);
      }
    }
    final table = input.copyWith(
      rows: rows,
      columnTypes: TabularValues.types(input.columns, rows),
    );
    return TableCleanup._(table, trimmedCells, emptyRows, duplicateRows);
  }
}
