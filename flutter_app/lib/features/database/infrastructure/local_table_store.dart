// Persiste las tablas editables de Nano en un único espacio local.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import '../domain/data_models.dart';

final class LocalTableStore {
  const LocalTableStore();

  /// Carga el espacio local y conserva números, booleanos, texto y nulos.
  Future<Map<String, DataTable>> load() async {
    final file = await _file();
    if (!await file.exists()) return {};
    final content = await file.readAsString();
    return Isolate.run(() {
      final entries = jsonDecode(content) as List<dynamic>;
      return {
        for (final entry in entries)
          entry['name'] as String: DataTable(
            name: entry['name'] as String,
            columns: List<String>.from(entry['columns'] as List),
            rows: [
              for (final row in entry['rows'] as List)
                List<dynamic>.from(row as List),
            ],
            columnTypes: {
              for (final type in (entry['types'] as Map).entries)
                type.key as String: DataColumnType.values.byName(
                  type.value as String,
                ),
            },
          ),
      };
    });
  }

  /// Publica un archivo completo mediante renombre en el mismo directorio.
  Future<void> save(Map<String, DataTable> tables) async {
    final payload = await Isolate.run(
      () => jsonEncode([
        for (final table in tables.values)
          {
            'name': table.name,
            'columns': table.columns,
            'rows': table.rows,
            'types': table.columnTypes.map(
              (key, value) => MapEntry(key, value.name),
            ),
          },
      ]),
    );
    final file = await _file();
    final staging = await file.parent.createTemp('.tables-');
    try {
      final temporary = File('${staging.path}/tables.json');
      await temporary.writeAsString(payload, flush: true);
      await temporary.rename(file.path);
    } finally {
      try {
        await staging.delete(recursive: true);
      } on FileSystemException {
        // La limpieza auxiliar no invalida una escritura ya persistida.
      }
    }
  }

  /// Usa documentos privados de la app, separados de importaciones y exportes.
  Future<File> _file() async {
    final root = await getApplicationDocumentsDirectory();
    final directory = await Directory(
      '${root.path}/data_studio',
    ).create(recursive: true);
    return File('${directory.path}/tables.json');
  }
}
