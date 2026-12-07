import 'dart:convert';

import 'siata_live_client.dart';
import 'siata_live_models.dart';

/// Prepara una actualización de radar compacta y evita transferir el mismo barrido.
abstract final class SiataRadarBridge {
  /// Devuelve el script JS solo cuando la hora/hash de recepción cambió.
  static Future<({String time, String script})?> fetch(
    double? lat,
    double? lon,
    String? previousTime,
  ) async {
    if (lat == null ||
        lon == null ||
        !SiataZoneCatalog.isInValleDeAburra(lat, lon)) {
      return null;
    }
    final radar = await SiataLiveClient.fetchRadarStatus();
    if (radar == null || radar.lastFrameTime == previousTime) return null;
    final encoded = jsonEncode({
      'radar': radar.toJson(),
    }).replaceAll('<', r'\u003c');
    return (
      time: radar.lastFrameTime,
      script:
          'if (window.nanoApplySiataRadarData) { window.nanoApplySiataRadarData($encoded); }',
    );
  }
}
