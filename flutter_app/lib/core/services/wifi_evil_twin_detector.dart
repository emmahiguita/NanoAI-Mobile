// wifi_evil_twin_detector.dart — Detector pasivo de indicadores Evil Twin / Rogue AP.
// QUÉ HACE: Correlaciona los resultados de `WifiAuditChannelHandler` agrupando por SSID
//   para detectar anomalías de cifrado mixto, degradación de PMF (802.11w) u OUIs dispares.
// CÓMO FUNCIONA: Inspección 100% pasiva sobre mapas ya obtenidos del escaneo Wi-Fi Android
//   sin root, sin monitor mode y sin emitir tramas.
// POR QUÉ EXISTE: Aporta alerta temprana defensiva contra APs clonados (< 90L, SRP).
library;

/// Analizador pasivo de anomalías multi-BSSID sobre un mismo SSID Wi-Fi.
abstract final class WifiEvilTwinDetector {
  /// Devuelve alertas legibles cuando un mismo SSID presenta señales de clonación/downgrade.
  static List<String> detect(List<Map> networks) {
    final bySsid = <String, List<Map>>{};
    for (final net in networks) {
      final ssid = (net['ssid'] ?? '').toString().trim();
      if (ssid.isEmpty || ssid == '<Oculta>') continue;
      bySsid.putIfAbsent(ssid, () => []).add(net);
    }

    final alerts = <String>[];
    for (final entry in bySsid.entries) {
      final aps = entry.value;
      if (aps.length < 2) continue;
      final secs = aps.map((a) => (a['security'] ?? '').toString()).toSet();
      final pmfs = aps.map((a) => (a['pmf'] ?? '').toString()).toSet();
      final ouis = aps
          .map((a) => _oui((a['bssid'] ?? '').toString()))
          .where((o) => o.isNotEmpty)
          .toSet();

      final hasInsecure = secs.any(
        (s) => s.contains('INSEGURO') || s.contains('legado'),
      );
      if (secs.length > 1 && hasInsecure) {
        alerts.add(
          'SSID "${entry.key}" anuncia cifrados incompatibles (${secs.join(" vs ")}) '
          'entre ${aps.length} APs: posible Evil Twin / downgrade.',
        );
      } else if (pmfs.contains('Obligatorio') && pmfs.contains('No')) {
        alerts.add(
          'SSID "${entry.key}" mezcla APs con PMF 802.11w obligatorio y sin PMF: '
          'verifica que no exista un AP clonado.',
        );
      } else if (ouis.length > 1) {
        alerts.add(
          'SSID "${entry.key}" aparece con ${ouis.length} fabricantes OUI distintos '
          '(${ouis.join(", ")}): indicador pasivo (normal en malla heterogénea, revisar en red doméstica).',
        );
      }
    }
    return alerts;
  }

  static String _oui(String bssid) {
    final parts = bssid.trim().toUpperCase().split(':');
    return parts.length >= 3 ? '${parts[0]}:${parts[1]}:${parts[2]}' : '';
  }
}
