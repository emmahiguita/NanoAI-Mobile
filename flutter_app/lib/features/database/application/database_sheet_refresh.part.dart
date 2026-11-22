part of 'database_studio_source_actions.dart';

/// Despacha lecturas y escrituras de Sheets, conservando la fuente que inició la operación.
mixin _DatabaseSheetRefresh on _DatabaseSheetPreferences {
  bool _googleSheetsRefreshInProgress = false;
  bool _googleSheetsWriteInProgress = false;

  /// Guarda una celda remota por posición en la hoja de origen. La cuadrícula
  /// adopta el valor cuando el endpoint confirma la escritura.
  Future<void> _updateSheetCell(
    DataTable table,
    int row,
    int column,
    Object? value,
  ) async {
    final endpoint = table.syncEndpointUrl;
    final url = table.sourceUrl;
    if (_googleSheetsWriteInProgress ||
        _googleSheetsRefreshInProgress ||
        endpoint == null ||
        url == null) {
      return;
    }

    final revision = _sourceRevision;
    _googleSheetsWriteInProgress = true;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final saved = await sheetsSync.pushCellUpdate(
        syncEndpointUrl: endpoint,
        sheetUrl: url,
        rowIndex: row,
        columnIndex: column,
        columnName: table.columns[column],
        value: value,
      );
      if (!_isCurrent(revision)) return;
      if (!saved) {
        _fail(
          revision,
          'Google Sheets no confirmó el cambio. Sincroniza antes de editar de nuevo.',
        );
        return;
      }
      final updated = table.updateCell(
        rowIndex: row,
        columnIndex: column,
        newValue: value,
      );
      state = state.copyWith(
        tables: {...state.tables, table.name: updated},
        statusMessage: 'Celda guardada en Google Sheets',
        isLoading: false,
      );
    } catch (error) {
      _fail(revision, 'No se pudo guardar en Google Sheets: $error');
    } finally {
      _googleSheetsWriteInProgress = false;
    }
  }

  /// QUÉ: Sondea la hoja remota y detecta si hubo cambios reales en las celdas.
  /// CÓMO: Descarga los datos frescos de la hoja; si difieren de la versión en memoria,
  ///        actualiza el estado de las tablas y vuelve a ejecutar la consulta SQL activa.
  /// POR QUÉ: Proporciona la sincronización a tiempo real requerida sin crear procesos zombi ni recargas innecesarias.
  Future<void> _refreshGoogleSheets(
    String url,
    String? endpoint,
    String tableName,
  ) async {
    if (!mounted ||
        _googleSheetsRefreshInProgress ||
        _googleSheetsWriteInProgress ||
        state.isLoading) {
      return;
    }
    final existing = state.tables[tableName];
    if (existing?.sourceUrl != url || existing?.syncEndpointUrl != endpoint) {
      _stopGoogleSheetsSyncTimer();
      return;
    }

    final revision = _sourceRevision;
    _googleSheetsRefreshInProgress = true;
    try {
      final fresh = await sheetsSync.fetchSheet(
        url: url,
        syncEndpointUrl: endpoint,
        customTableName: tableName,
      );
      if (!_isCurrent(revision) || !_isCurrentTable(url, endpoint, tableName)) {
        return;
      }
      final current = state.tables[tableName];
      if (current == null) return;

      final now = DateTime.now();
      if (_sameTableData(current, fresh)) {
        state = state.copyWith(lastSyncedAt: now);
        return;
      }

      final tables = Map<String, DataTable>.from(state.tables)
        ..[tableName] = fresh;
      state = state.copyWith(
        tables: tables,
        clearError: true,
        isLiveSyncActive: true,
        lastSyncedAt: now,
      );
      if (_isCurrent(revision) && state.queryResult != null) {
        await executeCurrentQuery();
      }
      if (_isCurrent(revision)) {
        state = state.copyWith(
          statusMessage:
              'Sincronizado en tiempo real · ${fresh.rowCount} filas',
        );
      }
    } catch (_) {
      if (_isCurrent(revision)) {
        state = state.copyWith(
          statusMessage: 'Reintentando sincronización con Google Sheets...',
        );
      }
    } finally {
      _googleSheetsRefreshInProgress = false;
    }
  }

  bool _isCurrentTable(String url, String? endpoint, String tableName) {
    final table = state.tables[tableName];
    return table?.sourceUrl == url && table?.syncEndpointUrl == endpoint;
  }

  bool _sameTableData(DataTable left, DataTable right) {
    if (left.columns.length != right.columns.length ||
        left.rows.length != right.rows.length) {
      return false;
    }
    for (var column = 0; column < left.columns.length; column++) {
      if (left.columns[column] != right.columns[column]) return false;
    }
    for (var row = 0; row < left.rows.length; row++) {
      if (left.rows[row].length != right.rows[row].length) return false;
      for (var column = 0; column < left.rows[row].length; column++) {
        if (left.rows[row][column] != right.rows[row][column]) return false;
      }
    }
    return true;
  }
}
