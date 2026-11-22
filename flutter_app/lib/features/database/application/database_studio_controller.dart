// QUÉ: coordina conexiones, consultas, importaciones y exportaciones de Data Studio.
// CÓMO: elige SQLite nativo para bases reales y el motor local para tablas importadas.
// POR QUÉ: mantiene la UI separada de archivos, plataforma y generación de informes.

library;

import 'dart:async';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/database_port.dart';
import '../infrastructure/device_data_file_picker.dart';
import '../infrastructure/local_table_store.dart';
import '../infrastructure/native_sqlite_gateway.dart';
import 'database_report_coordinator.dart';
import 'database_session_loader.dart';
import 'database_studio_export_actions.dart';
import 'database_studio_source_actions.dart';
import 'database_studio_state.dart';
import 'google_sheets_sync_service.dart';
import 'sql_query_engine.dart';
import 'tabular_import_service.dart';

export 'database_studio_state.dart';

final databaseStudioControllerProvider =
    StateNotifierProvider<DatabaseStudioController, DatabaseStudioState>(
      (ref) => DatabaseStudioController(),
    );

class DatabaseStudioController extends DatabaseStudioSourceActions
    with DatabaseStudioExportActions {
  @override
  final DatabasePort database;
  @override
  final TabularImportService importer;
  @override
  final DeviceDataFilePicker filePicker;
  @override
  final DatabaseSessionLoader sessionLoader;
  @override
  final GoogleSheetsSyncService sheetsSync;
  @override
  final LocalTableStore localStore;

  @override
  final DatabaseReportCoordinator reports;

  // Último trabajo gana: impide que respuestas antiguas sobrescriban la UI.
  int _queryRevision = 0;

  DatabaseStudioController({
    this.database = const NativeSqliteGateway(),
    this.importer = const TabularImportService(),
    this.filePicker = const DeviceDataFilePicker(),
    this.sessionLoader = const DatabaseSessionLoader(),
    this.reports = const DatabaseReportCoordinator(),
    this.sheetsSync = const GoogleSheetsSyncService(),
    this.localStore = const LocalTableStore(),
  }) : super(
         const DatabaseStudioState(
           tables: {},
           selectedTableName: '',
           currentQuery: '',
         ),
       ) {
    unawaited(initializeDefaultDatabase());
  }

  /// QUÉ: Expone el estado actual de forma pública y segura para componentes y diálogos.
  /// CÓMO: Devuelve el getter protegido state sin violar las directrices de StateNotifier.
  /// POR QUÉ: Permite a widgets consultar el estado sin anotaciones de prueba ni acoplamiento indebido.
  DatabaseStudioState get currentState => state;

  void updateQueryText(String query) =>
      state = state.copyWith(currentQuery: query);

  /// Descarta la vista derivada sin modificar el texto de la consulta.
  void showSourceTable() {
    if (state.isLoading) return;
    invalidatePendingQuery();
    state = state.copyWith(
      clearQueryResult: true,
      clearError: true,
      statusMessage: 'Tabla de origen',
    );
  }

  /// Al seleccionar una tabla, muestra su fuente completa o la vista SQLite.
  void selectTable(String tableName) {
    if (state.isLoading || !state.tables.containsKey(tableName)) return;
    invalidatePendingQuery();
    final query = state.databasePath == null
        ? 'SELECT * FROM $tableName;'
        : 'SELECT * FROM "${tableName.replaceAll('"', '""')}";';
    state = state.copyWith(
      selectedTableName: tableName,
      currentQuery: query,
      clearError: true,
      clearQueryResult: true,
      statusMessage: 'Tabla seleccionada',
    );
    if (state.databasePath != null) unawaited(executeCurrentQuery());
  }

  /// Ejecuta la consulta explícita y publica resultados de la revisión vigente.
  @override
  Future<void> executeCurrentQuery() async {
    final query = state.currentQuery.trim();
    if (query.isEmpty || state.isLoading) return;
    final revision = ++_queryRevision;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final path = state.databasePath;
      final tables = state.tables;
      final result = path == null
          ? await Isolate.run(
              () => SqlQueryEngine.executeMemoryQuery(
                query: query,
                tables: tables,
              ),
            )
          : await database.execute(path: path, query: query);
      if (!mounted || revision != _queryRevision) return;
      final history = _remember(query, state.queryHistory);
      final count = result.affectedRows ?? result.rowCount;
      final resultKind = result.affectedRows == null
          ? 'devueltas'
          : 'afectadas';
      state = state.copyWith(
        isLoading: false,
        queryResult: result,
        queryHistory: history,
        errorMessage: result.errorMessage,
        clearError: result.isSuccess,
        statusMessage: result.isSuccess
            ? 'Consulta completada en ${result.executionTimeMs} ms · '
                  '$count filas $resultKind'
                  '${result.truncated ? ' · vista limitada a datos recibidos' : ''}'
            : 'La consulta no se completó',
      );
    } catch (error) {
      if (!mounted || revision != _queryRevision) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Fallo de ejecución: $error',
      );
    }
  }

  @override
  void invalidatePendingQuery() => _queryRevision++;

  @override
  void dispose() {
    disposeGoogleSheetsSync();
    super.dispose();
  }

  static List<String> _remember(String query, List<String> previous) {
    final history = <String>[query, ...previous.where((item) => item != query)];
    return history.take(20).toList(growable: false);
  }
}
