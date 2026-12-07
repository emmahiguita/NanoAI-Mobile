// ideam_socrata_client.dart — Cliente oficial Socrata IDEAM (`57sv-p2fu`) para toda Colombia.
// QUÉ HACE: Descarga en vivo lecturas automáticas IDEAM (precipitación 10m, velocidad/dirección del
//           viento y temperatura) cercanas a cualquier coordenada de Colombia sin requerir API key.
// CÓMO FUNCIONA: Consulta `datos.gov.co/resource/57sv-p2fu.json` por bounding box (±0.45°), cachea
//                5 min en RAM por coordenada y genera resumen + GeoJSON de viento compatible con MapLibre.
// POR QUÉ EXISTE: Aporta mediciones terrestres oficiales fuera del Valle de Aburrá (< 165 líneas).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'rain_eta_calculator.dart';

/// Instantánea regional de estaciones automáticas IDEAM cercanas al punto consultado.
class IdeamRegionSnapshot {
  const IdeamRegionSnapshot({
    required this.nearestStationName,
    required this.municipality,
    required this.distanceKm,
    required this.stationCount,
    required this.summary,
    required this.windStationsGeoJson,
    required this.rainStationsGeoJson,
    this.rainMm,
    this.windKmh,
    this.windDirDeg,
    this.tempC,
  });

  final String nearestStationName;
  final String municipality;
  final double distanceKm;
  final int stationCount;
  final String summary;
  final Map<String, dynamic> windStationsGeoJson;
  final Map<String, dynamic> rainStationsGeoJson;
  final double? rainMm;
  final double? windKmh;
  final double? windDirDeg;
  final double? tempC;
}

class _IdeamStationAgg {
  _IdeamStationAgg(this.name, this.muni, this.lat, this.lon, this.distKm);
  final String name;
  final String muni;
  final double lat;
  final double lon;
  final double distKm;
  double? rainMm;
  double? windKmh;
  double? windDirDeg;
  double? tempC;
}

/// Cliente Socrata SODA (`57sv-p2fu`, CC BY-SA 4.0) para estaciones meteorológicas IDEAM de Colombia.
abstract final class IdeamSocrataClient {
  static const _ttl = Duration(minutes: 5);
  static final Map<String, ({IdeamRegionSnapshot snap, DateTime at})> _cache = {};

  /// Verifica si ([lat], [lon]) cae dentro del territorio continental/insular de Colombia.
  static bool isInColombia(double lat, double lon) =>
      lat >= -4.3 && lat <= 13.5 && lon >= -81.8 && lon <= -66.8;

  /// Consulta hasta 200 lecturas recientes en ±0.45° (lluvia, viento y temperatura).
  static Future<IdeamRegionSnapshot?> fetchNear(
    double lat,
    double lon, {
    http.Client? sharedClient,
  }) async {
    if (!isInColombia(lat, lon)) return null;
    final key = '${lat.toStringAsFixed(1)},${lon.toStringAsFixed(1)}';
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < _ttl) return cached.snap;

    final client = sharedClient ?? http.Client();
    try {
      final where = 'latitud>${(lat - 0.45).toStringAsFixed(3)} AND latitud<${(lat + 0.45).toStringAsFixed(3)}'
          ' AND longitud>${(lon - 0.45).toStringAsFixed(3)} AND longitud<${(lon + 0.45).toStringAsFixed(3)}';
      final uri = Uri.https('www.datos.gov.co', '/resource/57sv-p2fu.json', {
        r'$where': where,
        r'$order': 'fechaobservacion DESC',
        // 200 filas: 60 podían ser todas de lluvia y dejar fuera viento/dirección.
        r'$limit': '200',
      });
      final resp = await client.get(uri, headers: {'User-Agent': 'NanoAI-Mobile/1.0'}).timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return null;

      final rows = jsonDecode(utf8.decode(resp.bodyBytes));
      if (rows is! List || rows.isEmpty) return null;

      final nowCo = DateTime.now().toUtc().subtract(const Duration(hours: 5));
      final byStation = <String, _IdeamStationAgg>{};

      for (final raw in rows) {
        if (raw is! Map) continue;
        final obsRaw = raw['fechaobservacion']?.toString();
        final obs = obsRaw == null ? null : DateTime.tryParse(obsRaw);
        if (obs != null && nowCo.difference(obs).abs() > const Duration(hours: 6)) continue;

        final code = raw['codigoestacion']?.toString() ?? '';
        final sLat = double.tryParse(raw['latitud']?.toString() ?? '');
        final sLon = double.tryParse(raw['longitud']?.toString() ?? '');
        final val = double.tryParse(raw['valorobservado']?.toString() ?? '');
        if (code.isEmpty || sLat == null || sLon == null || val == null) continue;

        final agg = byStation.putIfAbsent(code, () {
          final rawName = '${raw['nombreestacion'] ?? 'Estación IDEAM'}'.replaceAll(RegExp(r'\s*\[[^\]]+\]'), '').trim();
          final muni = '${raw['municipio'] ?? ''}'.trim();
          return _IdeamStationAgg(rawName, muni, sLat, sLon, RainEtaCalculator.haversineKm(lat, lon, sLat, sLon));
        });

        final desc = '${raw['descripcionsensor'] ?? ''}'.toLowerCase();
        final unit = '${raw['unidadmedida'] ?? ''}'.toLowerCase();
        if (desc.contains('precipitaci')) {
          agg.rainMm ??= val;
        } else if (desc.contains('velocidad del viento')) {
          agg.windKmh ??= unit.contains('m/s') ? val * 3.6 : val;
        } else if (desc.contains('direcci') && desc.contains('viento')) {
          agg.windDirDeg ??= val;
        } else if (desc.contains('temperatura')) {
          agg.tempC ??= val;
        }
      }

      if (byStation.isEmpty) return null;
      final stations = byStation.values.toList()..sort((a, b) => a.distKm.compareTo(b.distKm));
      final top = stations.first;

      final feats = <Map<String, dynamic>>[
        for (final s in stations)
          if (s.windKmh != null && s.windDirDeg != null)
            {
              'type': 'Feature',
              'geometry': {'type': 'Point', 'coordinates': [s.lon, s.lat]},
              'properties': {
                'nombre': s.name,
                'viento': double.parse(s.windKmh!.toStringAsFixed(1)),
                'dir': s.windDirDeg!.round(),
              },
            },
      ];

      final rainFeats = <Map<String, dynamic>>[
        for (final s in stations)
          if (s.rainMm != null && s.rainMm! >= 0.2)
            {
              'type': 'Feature',
              'geometry': {'type': 'Point', 'coordinates': [s.lon, s.lat]},
              'properties': {
                'nombre': s.muni.isNotEmpty ? '${s.name} (${s.muni})' : s.name,
                'rain15m': double.parse(s.rainMm!.toStringAsFixed(1)),
              },
            },
      ];

      final parts = <String>[
        if (top.rainMm != null) '${top.rainMm!.toStringAsFixed(1)} mm/10m',
        if (top.windKmh != null) 'viento ${top.windKmh!.toStringAsFixed(1)} km/h',
        if (top.tempC != null) '${top.tempC!.toStringAsFixed(1)} °C',
      ];
      final locLabel = top.muni.isNotEmpty ? '${top.nearestLabel}, ${top.muni}' : top.name;
      final summary = 'IDEAM ($locLabel · a ${top.distKm.toStringAsFixed(1)} km)'
          '${parts.isNotEmpty ? ': ${parts.join(' · ')}' : ''}';

      final snap = IdeamRegionSnapshot(
        nearestStationName: top.name,
        municipality: top.muni,
        distanceKm: top.distKm,
        stationCount: stations.length,
        summary: summary,
        windStationsGeoJson: {'type': 'FeatureCollection', 'features': feats},
        rainStationsGeoJson: {'type': 'FeatureCollection', 'features': rainFeats},
        rainMm: top.rainMm,
        windKmh: top.windKmh,
        windDirDeg: top.windDirDeg,
        tempC: top.tempC,
      );
      if (_cache.length >= 12) _cache.remove(_cache.keys.first);
      _cache[key] = (snap: snap, at: DateTime.now());
      return snap;
    } on Object {
      return null;
    } finally {
      if (sharedClient == null) client.close();
    }
  }
}

extension on _IdeamStationAgg {
  String get nearestLabel => name;
}
