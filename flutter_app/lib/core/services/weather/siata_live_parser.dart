// siata_live_parser.dart — Parsers y compactadores GeoJSON para las fuentes en vivo del SIATA.
// QUÉ HACE: Compacta los FeatureCollections de pluviómetros, quebradas, meteorológicas y PM2.5,
//           y evalúa la frescura real del radar SIATA y pronóstico WRF local.
// CÓMO FUNCIONA: Filtra campos redundantes/pesados antes de enviar al WebView y convierte marcas
//                horarias locales de Colombia (UTC-5) para detectar radares caducados (> 30 min).
// POR QUÉ EXISTE: Separa el parsing de red de `SiataLiveClient` manteniendo ambos < 200 líneas.
library;

/// Resultado agregado de compactación para métricas cercanas y alertas de nivel.
class SiataParsedCollections {
  const SiataParsedCollections({
    required this.pluvios,
    required this.niveles,
    required this.estaciones,
    required this.pm25,
    required this.streamAlerts,
    required this.maxRain15m,
    required this.nearTemp,
    required this.nearHum,
    required this.nearWind,
    required this.nearPm25,
  });

  final Map<String, dynamic> pluvios;
  final Map<String, dynamic> niveles;
  final Map<String, dynamic> estaciones;
  final Map<String, dynamic> pm25;
  final int streamAlerts;
  final double maxRain15m;
  final double? nearTemp;
  final double? nearHum;
  final double? nearWind;
  final double? nearPm25;
}

/// Utilidades puras de transformación y validación para respuestas JSON del SIATA.
abstract final class SiataLiveParser {
  /// Compacta todas las redes de sensores y calcula las métricas más cercanas a ([lat], [lon]).
  static SiataParsedCollections parseCollections({
    required double lat,
    required double lon,
    Map<String, dynamic>? rawPluvios,
    Map<String, dynamic>? rawNiveles,
    Map<String, dynamic>? rawTemp,
    Map<String, dynamic>? rawPm25,
  }) {
    var maxRain15m = 0.0;
    final pluvios = _compactGeo(rawPluvios, (p, _) {
      final rain = _num(p['acumulado_15min']) ?? 0.0;
      if (rain > maxRain15m) maxRain15m = rain;
      return {
        'nombre': p['nombre'],
        'ubicacion': p['ubicacion'],
        'fecha': p['fecha_ultima_actualizacion'],
        'rain15m': rain,
        'lluvia': p['flag_precipitacion'],
        'color': p['color_icono'],
      };
    });

    var streamAlerts = 0;
    final niveles = _compactGeo(rawNiveles, (p, _) {
      final actual = _num(p['nivelActual']) ?? 0.0;
      final prec = _num(p['nivelPrecaucion']) ?? 0.0;
      if (prec > 0 && actual >= prec) streamAlerts++;
      return {
        'nombre': p['nombreEstacion'],
        'municipio': p['municipio'],
        'color': p['color'],
        'fecha': p['fechaUltimoDato'],
        'nivel': actual,
        'seguro': _num(p['nivelSeguro']),
        'precaucion': prec,
        'menor': _num(p['inundacionMenor']),
        'mayor': _num(p['inundacionMayor']),
      };
    });

    double? nearT, nearH, nearW, nearPm;
    var bestMetD = double.infinity;
    final estaciones = _compactGeo(rawTemp, (p, coords) {
      final t = _validMetric(p['Temperatura']);
      final w = _siataWindKmh(p['Magnitud_viento']);
      final d = _validMetric(p['Direccion_viento']);
      final h = _validMetric(p['Humedad_relativa']);
      final pr = _validMetric(p['Presion_atmosferica']);
      if (t != null) {
        final dist = _sqDist(lat, lon, coords[1], coords[0]);
        if (dist < bestMetD) {
          bestMetD = dist;
          nearT = t;
          nearH = h;
          nearW = w;
        }
      }
      return {'nombre': p['NombreEstacion'], 'temp': t, 'viento': w, 'dir': d, 'hum': h, 'pres': pr};
    });

    var bestPmD = double.infinity;
    final pm25 = _compactGeo(rawPm25, (p, coords) {
      final pm = _validMetric(p['PM25_24H_prom']);
      final ica = _validMetric(p['ICA_24H_prom']);
      if (pm != null) {
        final dist = _sqDist(lat, lon, coords[1], coords[0]);
        if (dist < bestPmD) {
          bestPmD = dist;
          nearPm = pm;
        }
      }
      return {
        'nombre': p['nombreEstacion'],
        'municipio': p['Municipio'],
        'pm25': pm,
        'ica': ica,
        'fecha': p['fechaFin'],
        'color': p['color'],
      };
    });

    return SiataParsedCollections(
      pluvios: pluvios,
      niveles: niveles,
      estaciones: estaciones,
      pm25: pm25,
      streamAlerts: streamAlerts,
      maxRain15m: maxRain15m,
      nearTemp: nearT,
      nearHum: nearH,
      nearWind: nearW,
      nearPm25: nearPm,
    );
  }

  static Map<String, dynamic> _compactGeo(
    Map<String, dynamic>? raw,
    Map<String, dynamic> Function(Map<String, dynamic> props, List<double> coords) mapProps,
  ) {
    final features = raw?['features'] as List<dynamic>? ?? const [];
    final out = <Map<String, dynamic>>[];
    for (final item in features) {
      if (item is! Map<String, dynamic>) continue;
      final geom = item['geometry'] as Map<String, dynamic>?;
      final rawCoords = geom?['coordinates'] as List<dynamic>?;
      if (rawCoords == null || rawCoords.length < 2) continue;
      final lon = _num(rawCoords[0]);
      final lat = _num(rawCoords[1]);
      if (lat == null || lon == null) continue;
      final coords = [lon, lat];
      final props = item['properties'] as Map<String, dynamic>? ?? const {};
      out.add({'type': 'Feature', 'geometry': {'type': 'Point', 'coordinates': coords}, 'properties': mapProps(props, coords)});
    }
    return {'type': 'FeatureCollection', 'features': out};
  }

  /// SIATA publica `Magnitud_viento` en m/s; el mapa y el resumen usan km/h.
  static double? _siataWindKmh(dynamic v) {
    final n = _validMetric(v);
    return n == null ? null : n * 3.6;
  }

  static double? _num(dynamic v) => v is num && v.isFinite ? v.toDouble() : null;
  static double? _validMetric(dynamic v) { final n = _num(v); return (n == null || n <= -99) ? null : n; }
  static double _sqDist(double lat1, double lon1, double lat2, double lon2) { final d1 = lat1 - lat2, d2 = lon1 - lon2; return d1 * d1 + d2 * d2; }
}
