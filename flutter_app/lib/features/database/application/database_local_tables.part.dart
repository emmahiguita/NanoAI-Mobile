part of 'database_studio_source_actions.dart';

/// Escribe tablas locales y actualiza la cuadrícula después de guardar.
mixin _DatabaseLocalTables on _DatabaseSheetsSession {
  LocalTableStore get localStore;
  bool _localWriteInProgress = false;

  /// Recupera las tablas locales al volver de SQLite o Google Sheets.
  Future<void> openLocalTables() async {
    if (_localWriteInProgress) return;
    final revision = _begin();
    unawaited(_removeSavedGoogleSheetsConnection());
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final tables = await localStore.load();
      if (_isCurrent(revision)) {
        _showLocal(tables, tables.keys.firstOrNull ?? '', 'Tablas locales');
      }
    } catch (error) {
      _fail(revision, 'No se pudieron abrir las tablas locales: $error');
    }
  }

  /// Genera una tabla sin datos de ejemplo a partir del nombre y las columnas.
  Future<bool> createLocalTable(String name, List<String> columns) async {
    if (_localWriteInProgress) return false;
    final tableName = name.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]+'), '_');
    if (tableName.isEmpty || columns.isEmpty) return false;
    final revision = _begin();
    final headers = TabularValues.headers(columns);
    unawaited(_removeSavedGoogleSheetsConnection());
    return _addLocalTable(
      DataTable(name: tableName, columns: headers, rows: const []),
      revision,
      'Tabla creada',
    );
  }

  /// Agrega el archivo o tabla al catálogo local con un nombre disponible.
  Future<bool> _addLocalTable(DataTable table, int revision, String message) {
    if (table.columns.isEmpty) {
      return Future.value(_fail(revision, 'El archivo no contiene columnas.'));
    }
    return _writeLocal(revision, (tables) {
      final names = tables.keys.map((key) => key.toLowerCase()).toSet();
      final base = table.name.isEmpty ? 'tabla' : table.name;
      var name = base;
      var suffix = 2;
      while (names.contains(name.toLowerCase())) {
        name = '${base}_${suffix++}';
      }
      tables[name] = table.copyWith(name: name);
      return name;
    }, message);
  }

  /// Agrega una fila vacía que queda disponible para edición inmediata.
  Future<void> appendLocalRow(DataTable original) async {
    await _replaceLocal(
      original,
      original.copyWith(
        rows: [
          ...original.rows,
          List<Object?>.filled(original.columnCount, null),
        ],
      ),
      'Fila añadida',
    );
  }

  /// Agrega una columna con nombre único sin desplazar los datos existentes.
  Future<void> appendLocalColumn(DataTable original, String name) async {
    if (name.trim().isEmpty) return;
    final headers = TabularValues.headers([...original.columns, name]);
    final rows = [
      for (final row in original.rows)
        List<Object?>.generate(
          headers.length,
          (index) => index < row.length ? row[index] : null,
        ),
    ];
    await _replaceLocal(
      original,
      original.copyWith(
        columns: headers,
        rows: rows,
        columnTypes: {
          ...original.columnTypes,
          headers.last: DataColumnType.text,
        },
      ),
      'Columna añadida',
    );
  }

  /// Obtiene una vista previa sin bloquear la presentación ni alterar los datos.
  Future<TableCleanup> previewCleanup(DataTable table) =>
      Isolate.run(() => TableCleanup.preview(table));

  /// Guarda la depuración si la vista previa sigue correspondiendo a la tabla activa.
  Future<void> applyCleanup(DataTable original, TableCleanup cleanup) async {
    if (!cleanup.hasChanges) return;
    await _replaceLocal(original, cleanup.table, 'Depuración guardada');
  }

  /// Edita la fila original con índices estables. Los resultados SQL son vistas.
  Future<void> updateTableCell({
    required int rowIndex,
    required int columnIndex,
    required dynamic value,
    DataTable? expectedTable,
  }) async {
    final table = state.editableDisplayTable;
    if (table == null ||
        (expectedTable != null && !identical(table, expectedTable))) {
      return;
    }
    if (rowIndex < 0 ||
        rowIndex >= table.rowCount ||
        columnIndex < 0 ||
        columnIndex >= table.columnCount) {
      return;
    }
    final parsed = value is String ? TabularValues.parse(value) : value;
    if (table.isGoogleSheet) {
      await _updateSheetCell(table, rowIndex, columnIndex, parsed);
      return;
    }
    final edited = table.updateCell(
      rowIndex: rowIndex,
      columnIndex: columnIndex,
      newValue: parsed,
    );
    await _replaceLocal(
      table,
      edited.copyWith(
        columnTypes: TabularValues.types(edited.columns, edited.rows),
      ),
      'Celda guardada',
    );
  }

  /// Comprueba la identidad de la tabla para descartar diálogos que quedaron abiertos.
  Future<bool> _replaceLocal(
    DataTable original,
    DataTable updated,
    String message,
  ) {
    if (!state.isLocalWorkspace ||
        !identical(state.editableDisplayTable, original)) {
      return Future.value(false);
    }
    final revision = _begin();
    return _writeLocal(revision, (tables) {
      tables[original.name] = updated;
      return original.name;
    }, message);
  }

  /// Serializa escrituras locales y publica la nueva vista tras confirmar en disco.
  Future<bool> _writeLocal(
    int revision,
    String Function(Map<String, DataTable>) mutate,
    String message,
  ) async {
    _localWriteInProgress = true;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final tables = await localStore.load();
      if (!_isCurrent(revision)) return false;
      final name = mutate(tables);
      await localStore.save(tables);
      if (!_isCurrent(revision)) return false;
      _showLocal(tables, name, message);
      return true;
    } catch (error) {
      return _fail(revision, 'No se pudieron guardar los datos: $error');
    } finally {
      _localWriteInProgress = false;
    }
  }

  /// Muestra los datos completos y deja SELECT listo para su ejecución manual.
  void _showLocal(Map<String, DataTable> tables, String name, String message) {
    state = state.copyWith(
      tables: tables,
      selectedTableName: name,
      currentQuery: name.isEmpty ? '' : 'SELECT * FROM $name;',
      statusMessage: message,
      isLocalWorkspace: true,
      isLoading: false,
      isLiveSyncActive: false,
      clearDatabasePath: true,
      clearQueryResult: true,
      clearError: true,
    );
  }
}
