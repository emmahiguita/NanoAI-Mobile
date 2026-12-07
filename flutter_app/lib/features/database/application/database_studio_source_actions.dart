// QUÉ: selecciona una fuente local o remota y descarta respuestas obsoletas.
import 'dart:async';
import 'dart:isolate';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/data_models.dart';
import '../domain/database_port.dart';
import '../infrastructure/device_data_file_picker.dart';
import '../infrastructure/local_table_store.dart';
import 'database_session_loader.dart';
import 'database_studio_state.dart';
import 'google_sheets_sync_service.dart';
import 'tabular_import_service.dart';
import 'tabular_values.dart';
import 'table_cleanup.dart';
part 'database_sheet_preferences.part.dart';
part 'database_sheets_session.part.dart';
part 'database_sheet_refresh.part.dart';
part 'database_local_tables.part.dart';

/// Contrato común entre las fuentes, con una revisión por cambio de origen.
abstract class _DatabaseSourceState extends StateNotifier<DatabaseStudioState> {
  _DatabaseSourceState(super.state);
  DatabasePort get database;
  GoogleSheetsSyncService get sheetsSync;
  Future<void> executeCurrentQuery();
  void invalidatePendingQuery();
  void _stopGoogleSheetsSyncTimer();
  int _sourceRevision = 0;

  int _begin() {
    invalidatePendingQuery();
    return ++_sourceRevision;
  }

  bool _fail(int revision, String message) {
    if (!_isCurrent(revision)) return false;
    state = state.copyWith(isLoading: false, errorMessage: message);
    return false;
  }

  bool _isCurrent(int revision) => mounted && revision == _sourceRevision;
}

/// Puerta de entrada a archivos, SQLite, hojas conectadas y tablas locales.
abstract class DatabaseStudioSourceActions extends _DatabaseSourceState
    with
        _DatabaseSheetPreferences,
        _DatabaseSheetRefresh,
        _DatabaseSheetsSession,
        _DatabaseLocalTables {
  DatabaseStudioSourceActions(super.state);
  TabularImportService get importer;
  DeviceDataFilePicker get filePicker;
  DatabaseSessionLoader get sessionLoader;

  /// Abre las tablas guardadas antes de considerar fuentes externas.
  Future<void> initializeDefaultDatabase() async {
    final revision = _begin();
    state = state.copyWith(isLoading: true);
    try {
      final local = await localStore.load();
      if (!_isCurrent(revision)) return;
      if (local.isNotEmpty) {
        _showLocal(local, local.keys.first, 'Tablas locales');
        return;
      }
      final path = await database.ensureDefaultDatabase();
      if (!_isCurrent(revision)) return;
      await _openDatabase(path, 'SQLite local', revision);
    } on MissingPluginException {
      // Desktop/Web no registra el canal Android: conserva un espacio local
      // editable para que importar y crear tablas sigan siendo funcionales.
      if (_isCurrent(revision)) {
        _showLocal(
          const {},
          '',
          'Espacio local listo · importa o crea una tabla',
        );
      }
    } catch (error) {
      _fail(revision, 'No se pudo abrir el espacio de trabajo: $error');
    }
    if (_isCurrent(revision)) await _restoreGoogleSheetsConnection();
  }

  /// Cierra la fuente activa; los archivos de trabajo siguen en el dispositivo.
  void clearToBlankDatabase() {
    _begin();
    unawaited(_removeSavedGoogleSheetsConnection());
    state = const DatabaseStudioState(tables: {}, selectedTableName: '');
  }

  /// Abre el selector de archivos usando el importador normal del módulo.
  Future<bool> importFileFromDevice() async {
    try {
      final path = await filePicker.pick();
      return path != null && mounted && await importFromShellPath(path);
    } catch (error) {
      return _fail(
        _sourceRevision,
        'No se pudo abrir el selector de archivos: $error',
      );
    }
  }

  /// Abre la base SQLite privada disponible también desde el chat.
  Future<void> openDefaultSqlite() async {
    final revision = _begin();
    unawaited(_removeSavedGoogleSheetsConnection());
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final path = await database.ensureDefaultDatabase();
      if (_isCurrent(revision)) {
        await _openDatabase(path, 'SQLite local', revision);
      }
    } on MissingPluginException {
      if (_isCurrent(revision)) {
        _showLocal(
          const {},
          '',
          'SQLite nativo requiere Android · espacio local listo',
        );
      }
    } catch (error) {
      _fail(revision, 'No se pudo abrir SQLite local: $error');
    }
  }

  /// Mantiene el ejemplo SQLite como fuente explícita.
  Future<bool> openProfessionalDemo() async {
    final revision = _begin();
    unawaited(_removeSavedGoogleSheetsConnection());
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final path = await database.ensureDemoDatabase();
      return await _openDatabase(path, 'Ejemplo SQLite', revision);
    } catch (error) {
      return _fail(revision, 'No se pudo abrir el ejemplo: $error');
    }
  }

  /// Abre SQLite o guarda una copia editable de un archivo tabular.
  Future<bool> importFromShellPath(String path) async {
    if (_localWriteInProgress) return false;
    final revision = _begin();
    unawaited(_removeSavedGoogleSheetsConnection());
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (_isSqlite(path)) {
        return await _openDatabase(path, 'SQLite conectada', revision);
      }
      final table = await importer.fromFile(path);
      if (!_isCurrent(revision)) return false;
      return await _addLocalTable(table, revision, 'Archivo importado');
    } catch (error) {
      return _fail(revision, 'No se pudo importar: $error');
    }
  }

  /// Carga el esquema SQLite y deja la tabla lista para consulta.
  Future<bool> _openDatabase(String path, String message, int revision) async {
    final snapshot = await sessionLoader.load(database, path);
    if (!_isCurrent(revision)) return false;
    state = state.copyWith(
      tables: snapshot.tables,
      selectedTableName: snapshot.selectedTable,
      currentQuery: snapshot.query,
      databasePath: snapshot.path,
      isLocalWorkspace: false,
      isLoading: false,
      clearQueryResult: true,
      clearError: true,
      statusMessage: '$message · ${snapshot.tables.length} tablas',
    );
    if (snapshot.selectedTable.isNotEmpty) await executeCurrentQuery();
    return _isCurrent(revision);
  }

  static bool _isSqlite(String path) =>
      RegExp(r'\.(?:db|sqlite|sqlite3)$', caseSensitive: false).hasMatch(path);
}
