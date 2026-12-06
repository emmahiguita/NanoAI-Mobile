// QUÉ HACE: Suma las cámaras oficiales del SIMM que no publican fotografía
// (fotodetección y lectores de placas) como puntos informativos del mapa.
// CÓMO FUNCIONA: Devuelve de inmediato lo ya cacheado y refresca las capas en
// segundo plano, porque el MapServer responde en ~21 s en frío.
// POR QUÉ: La capa CCTV_Movilidad solo expone 81 cámaras con foto; las otras
// 117 cámaras oficiales quedaban invisibles, y esperarlas bloquearía el radar.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'rain_eta_calculator.dart';

/// Catálogo de cámaras SIMM sin fotografía pública, listo para el mapa.
abstract final class SimmMedellinCameraPoints {
  static const _base =
      'https://www.medellin.gov.co/servidormapas/rest/services/'
      'transporte/VC_Infraest_Gestion_Transito/MapServer';
  static const _cacheTtl = Duration(minutes: 10);
  static DateTime? _cachedAt;
  static List<Map<String, dynamic>> _cached = const [];
  static Future<void>? _inflight;

  /// Entrega lo cacheado al instante y dispara la descarga si está vencida.
  /// No espera a la red: el radar nunca debe depender de estas capas lentas.
  static List<Map<String, dynamic>> cached(double userLat, double userLon) {
    _ensureRefresh();
    return _rank(_cached, userLat, userLon);
  }

  /// Descarga en segundo plano una sola vez por vencimiento de caché.
  static void _ensureRefresh() {
    if (_inflight != null) return;
    if (_cachedAt != null && DateTime.now().difference(_cachedAt!) < _cacheTtl) return;
    _inflight = _load().whenComplete(() => _inflight = null);
  }

  /// Consulta ambas capas y publica el resultado ya deduplicado.
  static Future<void> _load() async {
    final client = http.Client();
    try {
      final layers = await Future.wait([
        _fetchLayer(client, 3, 'simm-fdt'),
        _fetchLayer(client, 1, 'simm-ars'),
      ]);
      final seen = <String>{};
      final merged = <Map<String, dynamic>>[];
      for (final camera in [...layers[0], ...layers[1]]) {
        // Dos capas pueden describir el mismo poste: se conserva el primero.
        final key = '${(camera['lat'] as double).toStringAsFixed(5)},'
            '${(camera['lon'] as double).toStringAsFixed(5)}';
        if (seen.add(key)) merged.add(camera);
      }
      if (merged.isNotEmpty) {
        _cached = List.unmodifiable(merged);
        _cachedAt = DateTime.now();
      }
      debugPrint('SIMM puntos: ${merged.length}');
    } on Object catch (error) {
      debugPrint('SIMM puntos error: $error');
      // Sin datos nuevos se conserva la caché anterior.
    } finally {
      client.close();
    }
  }

  /// Lee una capa puntual; solo pide los campos que se muestran en la ficha.
  static Future<List<Map<String, dynamic>>> _fetchLayer(
    http.Client client,
    int layerId,
    String kind,
  ) async {
    final fields = kind == 'simm-fdt'
        ? 'descripcion,direccion,latitud,longitud,operando,vel_max_k,sentido'
        : 'direccion,localizacion,name,latitud,longitud';
    try {
      final uri = Uri.parse('$_base/$layerId/query').replace(queryParameters: {
        'where': '1=1',
        'outFields': fields,
        'returnGeometry': 'true',
        'outSR': '4326',
        'f': 'json',
      });
      // El servidor tarda ~21 s la primera vez que resuelve esta consulta.
      final response = await client.get(uri).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        debugPrint('SIMM capa $layerId HTTP ${response.statusCode}');
        return const [];
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final features = decoded is Map ? decoded['features'] : null;
      if (features is! List) {
        debugPrint('SIMM capa $layerId sin features');
        return const [];
      }
      return [
        for (final feature in features)
          if (_parse(feature, kind) case final camera?) camera,
      ];
    } on Object catch (error) {
      debugPrint('SIMM capa $layerId error: $error');
      return const [];
    }
  }

  /// Normaliza atributos heterogéneos (FDT y ARS usan esquemas distintos).
  static Map<String, dynamic>? _parse(dynamic raw, String kind) {
    if (raw is! Map) return null;
    final attributes = raw['attributes'];
    final geometry = raw['geometry'];
    if (attributes is! Map) return null;
    var lat = (attributes['latitud'] as num?)?.toDouble();
    var lon = (attributes['longitud'] as num?)?.toDouble();
    if (geometry is Map && geometry['x'] is num && geometry['y'] is num) {
      lat = (geometry['y'] as num).toDouble();
      lon = (geometry['x'] as num).toDouble();
    }
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) return null;

    final address = '${attributes['direccion'] ?? ''}'.trim();
    final sector = '${attributes['localizacion'] ?? ''}'.trim();
    final isFdt = kind == 'simm-fdt';
    final label = isFdt
        ? _firstNonEmpty(['${attributes['descripcion'] ?? ''}'.trim(), address, 'Fotodetección SIMM'])
        : _firstNonEmpty([sector, address, '${attributes['name'] ?? ''}'.trim(), 'Lector de placas SIMM']);
    final detail = isFdt
        ? _fdtDetail(attributes)
        : 'Lector automático de placas (ARS) · ${_firstNonEmpty([address, sector])}';
    return {
      'name': label,
      'barrio': sector,
      'address': address,
      'lat': lat,
      'lon': lon,
      // Sin foto pública: la tarjeta muestra la ficha técnica, no una imagen rota.
      'url': '',
      'kind': kind,
      'source': 'SIMM Medellín',
      'lensLabel': isFdt ? 'Cámara de fotodetección' : 'Lector de placas (ARS)',
      'detail': detail,
      'ageMinutes': null,
    };
  }

  /// Resume estado y límite de la fotodetección para la ficha del mapa.
  static String _fdtDetail(Map attributes) {
    final parts = <String>['Fotodetección'];
    final status = '${attributes['operando'] ?? ''}'.trim();
    if (status.isNotEmpty) parts.add(status.toLowerCase());
    final speed = (attributes['vel_max_k'] as num?)?.round();
    if (speed != null && speed > 0) parts.add('$speed km/h');
    final heading = '${attributes['sentido'] ?? ''}'.trim();
    if (heading.isNotEmpty) parts.add(heading.toLowerCase());
    return parts.join(' · ');
  }

  static String _firstNonEmpty(List<String> values) =>
      values.firstWhere((value) => value.isNotEmpty, orElse: () => 'Cámara SIMM');

  /// Ordena por distancia sin alterar las coordenadas publicadas.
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
