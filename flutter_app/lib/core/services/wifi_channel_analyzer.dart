// wifi_channel_analyzer.dart — Analizador pasivo de congestión de canales Wi-Fi y WPS.
// QUÉ HACE: Evalúa los resultados de `WifiAuditChannelHandler` para recomendar el canal
//   2.4 GHz menos congestionado (1, 6 u 11) y alertar redes con WPS activo (IE 00:50:F2:04).
// CÓMO FUNCIONA: Cuenta APs por canal y banda usando únicamente datos pasivos del escaneo
//   Wi-Fi nativo de Android sin root.
// POR QUÉ EXISTE: Aporta recomendaciones accionables de hardening y rendimiento (< 75L, SRP).
library;

/// Analizador pasivo de saturación de canales y exposición WPS.
abstract final class WifiChannelAnalyzer {
  /// Genera un resumen de congestión de canales 2.4/5 GHz y redes con WPS anunciado.
  static String summarize(List<Map> networks) {
    if (networks.isEmpty) return '';
    final counts24 = <int, int>{1: 0, 6: 0, 11: 0};
    final counts5 = <int, int>{};
    final wpsSsids = <String>[];

    for (final net in networks) {
      final band = (net['band'] ?? '').toString();
      final ch = (net['channel'] as num?)?.toInt() ?? 0;
      if (band == '2.4 GHz' && ch >= 1 && ch <= 14) {
        // Agrupa canales solapados hacia su canal no-solapado más cercano (1, 6 u 11).
        final bucket = ch <= 3 ? 1 : (ch <= 8 ? 6 : 11);
        counts24[bucket] = (counts24[bucket] ?? 0) + 1;
      } else if (band == '5 GHz' && ch > 0) {
        counts5[ch] = (counts5[ch] ?? 0) + 1;
      }
      if (net['wpsEnabled'] == true) {
        final ssid = (net['ssid'] ?? '<Oculta>').toString();
        if (!wpsSsids.contains(ssid)) wpsSsids.add(ssid);
      }
    }

    final best24 = counts24.entries.reduce(
      (a, b) => a.value <= b.value ? a : b,
    );
    final buf = StringBuffer()
      ..writeln('=== CONGESTIÓN DE CANALES Y EXPOSICIÓN WPS ===')
      ..writeln(
        '2.4 GHz (canales no solapados): ch1=${counts24[1]} · '
        'ch6=${counts24[6]} · ch11=${counts24[11]} -> Recomendado: canal ${best24.key}',
      );
    if (counts5.isNotEmpty) {
      final top5 = counts5.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      buf.writeln(
        '5 GHz canales más ocupados: '
        '${top5.take(4).map((e) => "ch${e.key}(${e.value})").join(", ")}',
      );
    }
    if (wpsSsids.isNotEmpty) {
      buf.writeln(
        '[WARN] WPS detectado en beacon (IE 00:50:F2:04) en ${wpsSsids.length} red(es): '
        '${wpsSsids.take(6).join(", ")}. Desactiva WPS en tu router propio.',
      );
    }
    return buf.toString().trim();
  }
}
