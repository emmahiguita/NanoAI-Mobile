part of 'database_studio_source_actions.dart';

/// Restaura solamente las conexiones que el usuario guardó explícitamente.
mixin _DatabaseSheetPreferences on _DatabaseSourceState {
  static const _savedSheetUrlKey = 'database_studio_google_sheet_url';
  static const _savedSheetEndpointKey = 'database_studio_google_sheet_endpoint';
  Future<bool> connectRealtimeGoogleSheet(
    String url, {
    String? syncEndpointUrl,
    bool persistConnection = true,
  });
  int _sheetPreferenceRevision = 0;

  /// QUÉ: Restaura la última conexión persistida a Google Sheets al abrir la aplicación.
  /// CÓMO: Lee SharedPreferences; si existe URL guardada, la conecta y devuelve verdadero.
  /// POR QUÉ: Permite persistencia de sesión sin obligar al usuario a reintroducir la URL cada vez.
  Future<bool> _restoreGoogleSheetsConnection() async {
    try {
      final sourceRevision = _sourceRevision;
      final preferences = await SharedPreferences.getInstance();
      final url = preferences.getString(_savedSheetUrlKey);
      if (!mounted ||
          sourceRevision != _sourceRevision ||
          url == null ||
          url.isEmpty) {
        return false;
      }
      final endpoint = preferences.getString(_savedSheetEndpointKey);
      return await connectRealtimeGoogleSheet(
        url,
        syncEndpointUrl: endpoint,
        persistConnection: false,
      );
    } catch (_) {
      return false;
    }
  }

  /// QUÉ: Persiste los parámetros de conexión de Google Sheets en almacenamiento local.
  /// CÓMO: Escribe en SharedPreferences protegiendo contra carreras con _sheetPreferenceRevision.
  /// POR QUÉ: Garantiza que reconexiones asíncronas no sobrescriban cambios de fuente más recientes.
  Future<void> _saveGoogleSheetsConnection(
    String url,
    String? endpoint,
    int revision,
  ) async {
    final preferenceRevision = ++_sheetPreferenceRevision;
    final preferences = await SharedPreferences.getInstance();
    if (!_isCurrent(revision) ||
        preferenceRevision != _sheetPreferenceRevision) {
      return;
    }
    await preferences.setString(_savedSheetUrlKey, url.trim());
    if (endpoint == null || endpoint.isEmpty) {
      await preferences.remove(_savedSheetEndpointKey);
    } else {
      await preferences.setString(_savedSheetEndpointKey, endpoint);
    }
  }

  /// QUÉ: Elimina la preferencia guardada de Google Sheets.
  /// CÓMO: Cancela el timer de sincronización y borra las llaves de SharedPreferences.
  /// POR QUÉ: Usado al abrir SQLite o archivos locales para evitar reconectar Sheets indebidamente.
  Future<void> _removeSavedGoogleSheetsConnection() async {
    final preferenceRevision = ++_sheetPreferenceRevision;
    _stopGoogleSheetsSyncTimer();
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferenceRevision != _sheetPreferenceRevision) return;
      await preferences.remove(_savedSheetUrlKey);
      await preferences.remove(_savedSheetEndpointKey);
    } catch (_) {
      // SharedPreferences inaccesible no debe romper la experiencia local.
    }
  }
}
