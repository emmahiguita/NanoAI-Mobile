// siata_live_forecast_parser.dart — Parsers de estado del radar SIATA y pronóstico local WRF.
// QUÉ HACE: Evalúa la frescura de `animacion_radar.json` y extrae el resumen WRF diario por zona.
// CÓMO FUNCIONA: Convierte marcas horarias locales de Colombia (UTC-5) a UTC para detectar
//                cuadros de radar caducados (> 30 min) y normaliza rutas relativas `/../data/`.
// POR QUÉ EXISTE: Mantiene `siata_live_parser.dart` por debajo de 200 líneas (SRP).
library;

import 'siata_live_models.dart';

/// Utilidades de parseo para el manifiesto del radar SIATA y archivos `wrf*.json`.
abstract final class SiataLiveForecastParser {
  /// Evalúa si el manifiesto `animacion_radar.json` tiene barridos recientes (<= 30 min).
  static SiataRadarStatus? parseRadar(Map<String, dynamic>? raw) {
    // Rechaza fechas futuras: una diferencia absoluta haría pasar un reloj del proveedor adelantado por dato fresco.
    if (raw == null) return null;
    // Sin extensión del proveedor no se puede situar el barrido sobre el mapa.
    final west = _num(raw['west']), east = _num(raw['east']);
    final south = _num(raw['south']), north = _num(raw['north']);
    if (west == null || east == null || south == null || north == null ||
        west < -180 || east > 180 || south < -85.05113 || north > 85.05113 ||
        west >= east || south >= north) {
      return null;
    }
    final urls = raw['urls'] as List<dynamic>? ?? const [];
    final frames = <Map<String, String>>[];
    for (final entry in urls) {
      if (entry is! Map<String, dynamic>) continue;
      final t = '${entry['time'] ?? ''}'.trim();
      var img = '${entry['image'] ?? ''}'.trim();
      if (img.contains('/../data/')) {
        img = 'https://siata.gov.co/data/${img.split('/../data/').last}';
      }
      if (t.isNotEmpty && img.isNotEmpty) frames.add({'time': t, 'image': img});
    }
    final lastTime = frames.isEmpty ? '' : frames.last['time']!;
    final parsed = _parseColombiaTime(lastTime);
    final age = parsed == null ? null : DateTime.now().toUtc().difference(parsed);
    final ageMin = age?.inMinutes ?? 99999;
    return SiataRadarStatus(
      isFresh: age != null && !age.isNegative && age <= const Duration(minutes: 30),
      lastFrameTime: lastTime,
      ageMinutes: ageMin,
      bounds: [west, south, east, north],
      frames: frames,
    );
  }

  /// Extrae el pronóstico del día actual para la zona WRF consultada.
  static SiataWrfSummary? parseWrf(String zoneName, Map<String, dynamic>? raw) {
    final list = raw?['pronostico'] as List<dynamic>?;
    if (list == null || list.isEmpty) return null;
    final today = list.first as Map<String, dynamic>? ?? const {};
    return SiataWrfSummary(
      zoneName: zoneName,
      updatedAt: '${raw?['date'] ?? ''}'.trim(),
      tempMin: '${today['temperatura_minima'] ?? ''}'.trim(),
      tempMax: '${today['temperatura_maxima'] ?? ''}'.trim(),
      rainPeriods: {
        'madrugada': '${today['lluvia_madrugada'] ?? ''}',
        'manana': '${today['lluvia_mannana'] ?? ''}',
        'tarde': '${today['lluvia_tarde'] ?? ''}',
        'noche': '${today['lluvia_noche'] ?? ''}',
      },
    );
  }

  static DateTime? _parseColombiaTime(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})').firstMatch(raw);
    if (m == null) return null;
    return DateTime.utc(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      int.parse(m.group(4)!) + 5,
      int.parse(m.group(5)!),
    );
  }

  /// Lee coordenadas numéricas del proveedor y rechaza valores no finitos.
  static double? _num(dynamic v) {
    final value = v is num ? v.toDouble() : double.tryParse('$v');
    return value != null && value.isFinite ? value : null;
  }
}
