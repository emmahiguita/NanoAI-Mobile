// siata_camera_network.dart — Descubrimiento dinámico de las 97 cámaras reales SIATA.
// QUÉ HACE: Consulta `geoportal.siata.gov.co/fastgeoapi/cameras/` (cielo, capa límite, nivel de
//           quebradas y deprimidos) junto a las 5 FishEye 360° y valida cuáles tienen foto <= 30 min.
// CÓMO FUNCIONA: Limpia nombres técnicos desde la URL (`Quebrada Malpaso`), ordena por cercanía
//                al sector objetivo y ejecuta `HEAD` en paralelo sobre las candidatas más próximas.
// POR QUÉ EXISTE: Expande la cobertura real a toda la red pública SIATA (< 145 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'rain_eta_calculator.dart';

/// Resultado consolidado de cámaras SIATA (cielo/panorámicas + quebradas/deprimidos) y frescura.
typedef CameraDiscoveryResult = ({
  List<SiataSkyCamera> catalog,
  List<SiataSkyCamera> streamCatalog,
  Map<String, int> freshAges,
});

/// Descubridor dinámico de todas las cámaras en vivo del SIATA en el Valle de Aburrá.
abstract final class SiataCameraNetwork {
  static const _camerasUrl = 'https://geoportal.siata.gov.co/fastgeoapi/cameras/';
  // Incluye todas las categorías públicas que SIATA muestra en su visor.
  static const _skyKinds = {'cielo', 'capa_limite', 'fisheye', 'incendio', 'incendios', 'deslizamiento', 'deslizamientos'};
  static const _streamKinds = {'nivel', 'deprimido'};
  static const _cacheTtl = Duration(minutes: 3);

  static DateTime? _cachedAt;
  static List<SiataSkyCamera> _cachedSky = const [];
  static List<SiataSkyCamera> _cachedStream = const [];
  static Map<String, int> _cachedAges = const {};

  static String _cleanLabel(String raw) => raw
      .trim()
      .replaceAllMapped(RegExp(r'^(SIATA)([A-ZÁÉÍÓÚÑ])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'\s+'), ' ');

  static String _prettyName(Map<String, dynamic> props, String url, String kind) {
    final short = _cleanLabel('${props['short_name'] ?? ''}');
    if (short.isNotEmpty && !short.toLowerCase().contains('_camara_')) return short;
    final file = url.split('/').last.replaceAll('.jpg', '').replaceFirst('ultimacam_', '');
    if (file.isNotEmpty && (file.contains('nivel_') || file.contains('deprimido') || file.contains('puente_') || file.contains('inundacion_') || file.contains('drenaje_'))) {
      final clean = file.replaceFirst('nivel_', '').replaceFirst('quebrada_', 'Quebrada ');
      final words = clean.split('_').where((w) => w.isNotEmpty).map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
      return kind == 'deprimido' ? 'Deprimido $words' : (words.startsWith('Quebrada') ? words : 'Nivel $words');
    }
    return _cleanLabel('${props['nombre'] ?? 'SIATA'}');
  }

  static Future<CameraDiscoveryResult> discoverFresh(
    http.Client client, {
    required double lat,
    required double lon,
    bool forceRefresh = false,
  }) async {
    int byDist(SiataSkyCamera a, SiataSkyCamera b) => RainEtaCalculator.haversineKm(lat, lon, a.lat, a.lon)
        .compareTo(RainEtaCalculator.haversineKm(lat, lon, b.lat, b.lon));

    final now = DateTime.now();
    if (!forceRefresh && _cachedAt != null && now.difference(_cachedAt!) < _cacheTtl && _cachedAges.isNotEmpty) {
      return (
        catalog: [..._cachedSky]..sort(byDist),
        streamCatalog: [..._cachedStream]..sort(byDist),
        freshAges: Map<String, int>.from(_cachedAges),
      );
    }

    final skyByUrl = <String, SiataSkyCamera>{
      for (final cam in SiataSkyCameraCatalog.skyCameras) cam.url: cam,
    };
    final streamByUrl = <String, SiataSkyCamera>{};

    try {
      final resp = await client.get(Uri.parse(_camerasUrl)).timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        final feats = (decoded is Map<String, dynamic> ? decoded['features'] : null) as List<dynamic>? ?? const [];
        for (final raw in feats) {
          if (raw is! Map<String, dynamic>) continue;
          final props = raw['properties'] as Map<String, dynamic>?;
          final coords = (raw['geometry'] as Map<String, dynamic>?)?['coordinates'] as List<dynamic>?;
          if (props == null || coords == null || coords.length < 2) continue;
          final kind = '${props['tipo_key'] ?? ''}';
          final url = '${props['url'] ?? ''}'.trim();
          if (!url.startsWith('https://')) continue;
          final cLon = (coords[0] as num?)?.toDouble(), cLat = (coords[1] as num?)?.toDouble();
          if (cLat == null || cLon == null) continue;
          if (_skyKinds.contains(kind)) {
            final lbl = _cleanLabel('${props['short_name'] ?? props['nombre'] ?? 'SIATA'}');
            skyByUrl.putIfAbsent(url, () => SiataSkyCamera(name: lbl, url: url, lat: cLat, lon: cLon, kind: kind));
          } else if (_streamKinds.contains(kind)) {
            final lbl = _prettyName(props, url, kind);
            streamByUrl.putIfAbsent(url, () => SiataSkyCamera(name: lbl, url: url, lat: cLat, lon: cLon, kind: kind));
          }
        }
      }
    } on Object {
      // Mantiene las 5 FishEye base si fastgeoapi falla temporalmente.
    }

    final catalog = skyByUrl.values.toList()..sort(byDist);
    final streamCatalog = streamByUrl.values.toList()..sort(byDist);

    final allCams = <SiataSkyCamera>[...catalog, ...streamCatalog];
    final freshAges = <String, int>{};
    // Sonda HEAD en lotes paralelos de 24 sobre todas las ~97 cámaras sin saturar sockets.
    for (var i = 0; i < allCams.length; i += 24) {
      final batch = allCams.skip(i).take(24);
      await Future.wait(batch.map((cam) async {
        try {
          final head = await client.head(Uri.parse(cam.url)).timeout(const Duration(seconds: 2));
          if (head.statusCode != 200) return;
          final lm = head.headers['last-modified'];
          if (lm == null) return;
          final age = DateTime.now().toUtc().difference(HttpDate.parse(lm)).inMinutes;
          if (age >= 0 && age <= 30) freshAges[cam.url] = age;
        } on Object {
          // Ignora cámara caída o sin cabecera válida.
        }
      }));
    }

    if (freshAges.isNotEmpty) {
      _cachedAt = DateTime.now();
      _cachedSky = catalog;
      _cachedStream = streamCatalog;
      _cachedAges = Map<String, int>.unmodifiable(freshAges);
    }

    return (catalog: catalog, streamCatalog: streamCatalog, freshAges: freshAges);
  }

  /// Convierte TODAS las cámaras frescas SIATA (cielo + quebradas/deprimidos) para MapLibre.
  static List<Map<String, dynamic>> toWebCameras(CameraDiscoveryResult res, double lat, double lon) {
    final picked = <SiataSkyCamera>[
      ...res.catalog.where((c) => res.freshAges.containsKey(c.url)),
      ...res.streamCatalog.where((c) => res.freshAges.containsKey(c.url)),
    ];
    return [
      for (final cam in picked)
        {
          'name': cam.name,
          'lat': cam.lat,
          'lon': cam.lon,
          'url': cam.url,
          'kind': cam.kind,
          'source': 'SIATA',
          'lensLabel': switch (cam.kind) {
            'fisheye' => 'FishEye 360°',
            'incendio' || 'incendios' => 'Monitoreo de incendios',
            'deslizamiento' || 'deslizamientos' => 'Monitoreo de ladera',
            'nivel' => 'Cámara quebrada/nivel',
            'deprimido' => 'Deprimido vial',
            _ => 'Panorámica horizonte',
          },
          'bearingCardinal': RainEtaCalculator.bearingCardinal(lat, lon, cam.lat, cam.lon),
          'distanceKm': double.parse(RainEtaCalculator.haversineKm(lat, lon, cam.lat, cam.lon).toStringAsFixed(1)),
          'ageMinutes': res.freshAges[cam.url],
        },
    ];
  }
}
