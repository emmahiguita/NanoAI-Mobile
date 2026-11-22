part of 'database_studio_source_actions.dart';

/// Posee la conexión activa a Sheets y su ciclo de sincronización.
mixin _DatabaseSheetsSession on _DatabaseSheetRefresh {
  static const _sheetSyncInterval = Duration(seconds: 10);
  Timer? _googleSheetsSyncTimer;
  bool _sheetsVisible = true;

  /// Mantiene la entrada explícita de conexión desde el diálogo de Sheets.
  Future<bool> autoConnectGoogleSheets({
    String? sheetUrl,
    String? syncEndpointUrl,
  }) async {
    final targetUrl = (sheetUrl != null && sheetUrl.trim().isNotEmpty)
        ? sheetUrl.trim()
        : GoogleSheetsSyncService.defaultAutomatedSheetUrl;
    return connectRealtimeGoogleSheet(
      targetUrl,
      syncEndpointUrl: syncEndpointUrl,
      persistConnection: true,
    );
  }

  /// Conecta una hoja y restaura su URL al iniciar la app.
  /// Un endpoint de Apps Script habilita escritura y lectura periódica.
  /// QUÉ: Conecta una hoja de Google Sheets y activa sincronización continua en tiempo real.
  /// CÓMO: Descarga la estructura tabular inicial, guarda la preferencia en SharedPreferences
  ///        y arranca el temporizador periódico para recibir actualizaciones vivas cada 10 segundos.
  /// POR QUÉ: Permite al usuario colaborar en Google Sheets desde móvil o PC y ver los cambios
  ///          reflejados automáticamente sin intervención manual.
  @override
  Future<bool> connectRealtimeGoogleSheet(
    String url, {
    String? syncEndpointUrl,
    bool persistConnection = true,
  }) async {
    _stopGoogleSheetsSyncTimer();
    final revision = _begin();
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final endpoint = syncEndpointUrl?.trim();
      final table = await sheetsSync.fetchSheet(
        url: url,
        syncEndpointUrl: endpoint == null || endpoint.isEmpty ? null : endpoint,
      );
      if (!_isCurrent(revision)) return false;
      final syncMessage = table.syncEndpointUrl == null
          ? 'Google Sheets conectado · sincronización continua en tiempo real'
          : 'Google Sheets conectado · sincronización bidireccional activa';
      state = state.withImportedTable(table, syncMessage, isLiveSync: true);
      var saved = true;
      if (persistConnection) {
        try {
          await _saveGoogleSheetsConnection(
            url,
            table.syncEndpointUrl,
            revision,
          );
        } catch (_) {
          saved = false;
        }
      }
      if (!_isCurrent(revision)) return false;
      _startGoogleSheetsSync(table);
      state = state.copyWith(
        statusMessage: saved
            ? 'Sincronización activa · cada ${_sheetSyncInterval.inSeconds} s'
            : 'Sincronización activa · no se pudo guardar la reconexión automática',
      );
      return true;
    } catch (error) {
      return _fail(revision, 'No se pudo conectar Google Sheets: $error');
    }
  }

  /// QUÉ: Fuerza una sincronización inmediata bajo demanda con Google Sheets.
  /// CÓMO: Invoca _refreshGoogleSheets ignorando el temporizador sin esperar al próximo tick.
  /// POR QUÉ: Facilita comprobación manual instantánea si el usuario acaba de editar celdas en Sheets.
  Future<void> syncGoogleSheetsNow() async {
    final current = state.currentTable;
    if (current == null ||
        !current.isGoogleSheet ||
        current.sourceUrl == null) {
      return;
    }
    await _refreshGoogleSheets(
      current.sourceUrl!,
      current.syncEndpointUrl,
      current.name,
    );
  }

  /// QUÉ: Inicia el ciclo de sincronización en tiempo real para la tabla de Google Sheets.
  /// CÓMO: Limpia temporizadores previos e instancia un Timer.periodic cada 10s llamando a _refreshGoogleSheets.
  /// POR QUÉ: Asegura actualización en vivo tanto para hojas públicas directas como para endpoints Apps Script.
  void _startGoogleSheetsSync(DataTable table) {
    _stopGoogleSheetsSyncTimer();
    final url = table.sourceUrl;
    if (url == null || url.isEmpty) return;

    if (mounted) {
      state = state.copyWith(
        isLiveSyncActive: true,
        lastSyncedAt: DateTime.now(),
      );
    }

    _scheduleSheetRefresh(table);
  }

  /// Detiene el sondeo al ocultarse el módulo y lo reanuda al volver.
  void setSheetsVisible(bool visible) {
    if (_sheetsVisible == visible) return;
    _sheetsVisible = visible;
    _googleSheetsSyncTimer?.cancel();
    _googleSheetsSyncTimer = null;
    final table = state.currentTable;
    if (visible && state.isLiveSyncActive && table != null) {
      _scheduleSheetRefresh(table);
    }
  }

  /// Solo la pantalla activa mantiene un temporizador de lectura.
  void _scheduleSheetRefresh(DataTable table) {
    final url = table.sourceUrl;
    if (!_sheetsVisible || url == null || url.isEmpty) return;
    _googleSheetsSyncTimer = Timer.periodic(
      _sheetSyncInterval,
      (_) => unawaited(
        _refreshGoogleSheets(url, table.syncEndpointUrl, table.name),
      ),
    );
  }

  /// QUÉ: Cancela el temporizador activo y previene fugas de recursos y procesos zombi.
  /// CÓMO: Invoca cancel() sobre el Timer periódico de Dart y desactiva isLiveSyncActive.
  /// POR QUÉ: Crucial en el ciclo de vida para respetar la liberación de recursos (Dispose/SRP).
  @override
  void _stopGoogleSheetsSyncTimer() {
    _googleSheetsSyncTimer?.cancel();
    _googleSheetsSyncTimer = null;
    if (mounted && state.isLiveSyncActive) {
      state = state.copyWith(isLiveSyncActive: false);
    }
  }

  void disposeGoogleSheetsSync() => _stopGoogleSheetsSyncTimer();
}
