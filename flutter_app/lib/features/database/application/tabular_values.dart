import '../domain/data_models.dart';

/// Reglas de valores de una tabla. Preserva identificadores con ceros iniciales.
abstract final class TabularValues {
  /// Convierte entradas numéricas o booleanas sin descartar texto literal.
  static Object? parse(String text) {
    final value = text.trim();
    if (value.isEmpty) return text.isEmpty ? null : text;
    if (value != text || RegExp(r'^[+-]?0\d').hasMatch(value)) return text;
    if (value.toLowerCase() == 'true') return true;
    if (value.toLowerCase() == 'false') return false;
    if (RegExp(r'^[+-]?\d+$').hasMatch(value)) {
      return int.tryParse(value) ?? text;
    }
    final decimal = double.tryParse(value.replaceAll(',', '.'));
    return decimal != null && decimal.isFinite ? decimal : text;
  }

  /// Asigna nombre a cabeceras vacías y distingue duplicados sin mover columnas.
  static List<String> headers(Iterable<String> labels) {
    final used = <String>{};
    return [
      for (final (index, label) in labels.indexed)
        _unique(
          label.trim().isEmpty ? 'columna_${index + 1}' : label.trim(),
          used,
        ),
    ];
  }

  static String _unique(String name, Set<String> used) {
    var candidate = name;
    var suffix = 2;
    while (!used.add(candidate.toLowerCase())) {
      candidate = '${name}_${suffix++}';
    }
    return candidate;
  }

  /// Calcula tipos a partir de las celdas actuales, incluidas ediciones locales.
  static Map<String, DataColumnType> types(
    List<String> columns,
    List<List<dynamic>> rows,
  ) {
    return {
      for (final (index, name) in columns.indexed)
        name: _type(rows.map((row) => index < row.length ? row[index] : null)),
    };
  }

  static DataColumnType _type(Iterable<Object?> cells) {
    DataColumnType? type;
    for (final cell in cells) {
      if (cell == null || cell == '') continue;
      final current = switch (cell) {
        int() => DataColumnType.integer,
        double() => DataColumnType.real,
        bool() => DataColumnType.boolean,
        _ => DataColumnType.text,
      };
      if (type == null || type == current) {
        type = current;
      } else if ({
        type,
        current,
      }.containsAll({DataColumnType.integer, DataColumnType.real})) {
        type = DataColumnType.real;
      } else {
        return DataColumnType.text;
      }
    }
    return type ?? DataColumnType.text;
  }
}
