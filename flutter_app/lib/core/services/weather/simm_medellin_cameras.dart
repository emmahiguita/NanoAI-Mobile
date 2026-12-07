// QUÉ HACE: Consulta las fotos públicas SIMM junto con coordenadas puntuales oficiales.
// CÓMO FUNCIONA: Lee la capa GeoJSON de Medellín y descarta cámaras sin geometría o foto válida.
// POR QUÉ: Los centroides interpolados por corredor no representan la ubicación de una cámara.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'rain_eta_calculator.dart';

/// Obtiene cámaras SIMM usando la geometría puntual publicada por Medellín.
abstract final class SimmMedellinCameras {
  static const _queryUrl =
      'https://www.medellin.gov.co/servidormapas/rest/services/'
      'transporte/VC_Infraest_Gestion_Transito/MapServer/2/query';
  static const _cacheTtl = Duration(minutes: 3);
  static DateTime? _cachedAt;
  static List<Map<String, dynamic>> _cached = const [];

  /// Devuelve imágenes públicas con latitud y longitud exactas de la capa oficial.
  static Future<List<Map<String, dynamic>>> toWebCameras(
    http.Client client,
    double userLat,
    double userLon, {
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh && _cachedAt != null && now.difference(_cachedAt!) < _cacheTtl) {
      return _rank(_cached, userLat, userLon);
    }
    try {
      final uri = Uri.parse(_queryUrl).replace(queryParameters: const {
        'where': '1=1',
        'outFields': 'direccion,localizacion,link_foto',
        'returnGeometry': 'true',
        'outSR': '4326',
        'f': 'geojson',
      });
      final response = await client.get(uri, headers: const {'Accept': 'application/geo+json'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return const [];
      final features = decoded['features'];
      if (features is! List) return const [];
      final cameras = <Map<String, dynamic>>[];
      for (final raw in features) {
        final camera = _parseFeature(raw);
        if (camera != null) cameras.add(camera);
      }
      _cached = List.unmodifiable(cameras);
      _cachedAt = DateTime.now();
      return _rank(_cached, userLat, userLon);
    } on Object {
      return const [];
    }
  }

  /// Convierte solo puntos GeoJSON válidos y conserva la URL de foto del proveedor.
  static Map<String, dynamic>? _parseFeature(dynamic raw) {
    if (raw is! Map) return null;
    final properties = raw['properties'];
    final geometry = raw['geometry'];
    if (properties is! Map || geometry is! Map || geometry['coordinates'] is! List) return null;
    final coordinates = geometry['coordinates'] as List;
    if (coordinates.length < 2) return null;
    final lon = (coordinates[0] as num?)?.toDouble();
    final lat = (coordinates[1] as num?)?.toDouble();
    final rawPhoto = '${properties['LINK_FOTO'] ?? properties['link_foto'] ?? ''}'.trim();
    // Normaliza /simm/ -> /SIMM/ para evitar redirección HTTP (Mixed Content) en WebView.
    final photo = rawPhoto
        .replaceFirst('http://www.medellin.gov.co/', 'https://www.medellin.gov.co/')
        .replaceAll('/simm/', '/SIMM/');
    if (lat == null ||
        lon == null ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        !photo.startsWith('https://') ||
        photo.toLowerCase().endsWith('/imagen.jpg')) {
      return null;
    }
    final addr = '${properties['DIRECCION'] ?? properties['direccion'] ?? ''}'.trim();
    final loc = '${properties['LOCALIZACION'] ?? properties['localizacion'] ?? ''}'.trim();
    final label = loc.isNotEmpty ? loc : (addr.isNotEmpty ? addr : 'Cámara vial SIMM');
    return {
      'name': label,
      'barrio': loc,
      'address': addr,
      'lat': lat,
      'lon': lon,
      'url': photo,
      'kind': 'simm',
      'source': 'SIMM Medellín',
      'lensLabel': 'Fotografía vial oficial',
      'ageMinutes': null,
    };
  }

  /// Ordena por distancia real sin mover las coordenadas entregadas por el proveedor.
  static List<Map<String, dynamic>> _rank(
    List<Map<String, dynamic>> cameras,
    double userLat,
    double userLon,
  ) {
    final ranked = cameras.map((camera) {
      final lat = camera['lat'] as double;
      final lon = camera['lon'] as double;
      return (camera: camera, distance: RainEtaCalculator.haversineKm(userLat, userLon, lat, lon));
    }).toList()..sort((a, b) => a.distance.compareTo(b.distance));
    return [
      for (final item in ranked)
        {
          ...item.camera,
          'distanceKm': double.parse(item.distance.toStringAsFixed(1)),
          'bearingCardinal': RainEtaCalculator.bearingCardinal(
            userLat, userLon, item.camera['lat'] as double, item.camera['lon'] as double,
          ),
        },
    ];
  }
}
