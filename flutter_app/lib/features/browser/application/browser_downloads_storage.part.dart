part of 'browser_downloads_notifier.dart';

// browser_downloads_storage.part.dart — Serialización JSON de historial de descargas.
//
// QUÉ HACE:
// Persiste y restaura hasta 80 registros de [BrowserDownloadRecord] en `SharedPreferences`
// (`nano_browser_downloads_v1`), marcando descargas huérfanas previas como interrumpidas.
//
// CÓMO FUNCIONA:
// Convierte modelos a mapas JSON compactos y protege el borrado físico de archivos locales.
//
// POR QUÉ EXISTE:
// Separa la persistencia de `BrowserDownloadsNotifier` respetando SRP y `< 195` líneas.

abstract final class _BrowserDownloadsStorage {
  static const storageKey = 'nano_browser_downloads_v1';
  static const maxEntries = 80;

  static List<BrowserDownloadRecord> restore(
    SharedPreferences prefs, {
    required List<BrowserDownloadRecord> inFlight,
  }) {
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return inFlight;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return inFlight;
      final seen = {for (final item in inFlight) item.id};
      final restored = <BrowserDownloadRecord>[...inFlight];
      for (final entry in decoded.whereType<Map>()) {
        final id = (entry['id'] ?? '').toString();
        if (id.isEmpty || !seen.add(id)) continue;
        final rawStatus = (entry['status'] ?? 'completed').toString();
        final wasDownloading = rawStatus == BrowserDownloadStatus.downloading.name;
        restored.add(
          BrowserDownloadRecord(
            id: id,
            filename: (entry['filename'] ?? 'descarga').toString(),
            savedPath: (entry['savedPath'] ?? '').toString(),
            sourceUrl: (entry['sourceUrl'] ?? '').toString(),
            mimeType: (entry['mimeType'] ?? 'application/octet-stream').toString(),
            sizeBytes: (entry['sizeBytes'] as num?)?.toInt() ?? 0,
            receivedBytes: (entry['receivedBytes'] as num?)?.toInt() ?? 0,
            sha256: (entry['sha256'] ?? '').toString(),
            riskLevel: _parseRisk(entry['riskLevel']?.toString()),
            status: wasDownloading
                ? BrowserDownloadStatus.failed
                : _parseStatus(rawStatus),
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              (entry['createdAt'] as num?)?.toInt() ?? 0,
            ),
            errorMessage: wasDownloading
                ? 'Interrumpida al cerrar la aplicación'
                : entry['errorMessage']?.toString(),
          ),
        );
      }
      return restored.take(maxEntries).toList();
    } catch (_) {
      return inFlight;
    }
  }

  static Future<void> write(
    Future<SharedPreferences> prefsFuture,
    List<BrowserDownloadRecord> items,
  ) async {
    final payload = [
      for (final r in items.take(maxEntries))
        {
          'id': r.id,
          'filename': r.filename,
          'savedPath': r.savedPath,
          'sourceUrl': r.sourceUrl,
          'mimeType': r.mimeType,
          'sizeBytes': r.sizeBytes,
          'receivedBytes': r.receivedBytes,
          'sha256': r.sha256,
          'riskLevel': r.riskLevel.name,
          'status': r.status.name,
          'createdAt': r.createdAt.millisecondsSinceEpoch,
          if (r.errorMessage != null) 'errorMessage': r.errorMessage,
        },
    ];
    final prefs = await prefsFuture;
    await prefs.setString(storageKey, jsonEncode(payload));
  }

  static Future<void> safeDeleteFile(String path) async {
    final normalized = path.startsWith('file://')
        ? (Uri.tryParse(path)?.toFilePath() ?? path)
        : path;
    final allowed = normalized.contains('nano_downloads') ||
        normalized.contains('NanoAI/Music') ||
        normalized.contains('NanoAI/Videos');
    if (!allowed) return;
    try {
      final file = File(normalized);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Ignora si el archivo ya fue movido o limpiado por el usuario.
    }
  }

  static DownloadRiskLevel _parseRisk(String? raw) =>
      DownloadRiskLevel.values.where((v) => v.name == raw).firstOrNull ??
      DownloadRiskLevel.low;

  static BrowserDownloadStatus _parseStatus(String? raw) =>
      BrowserDownloadStatus.values.where((v) => v.name == raw).firstOrNull ??
      BrowserDownloadStatus.completed;
}
