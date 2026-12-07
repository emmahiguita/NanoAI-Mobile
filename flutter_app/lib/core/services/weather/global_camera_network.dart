import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

import 'colombia_camera_network.dart';
import 'geonet_camera_network.dart';
import 'ideam_socrata_client.dart';
import 'igepn_camera_network.dart';
import 'rain_eta_calculator.dart';

typedef _RawGlobalCam = ({String name, String url, String? videoUrl, double lat, double lon, String kind, String source, String lensLabel});

/// Cliente on-demand para redes abiertas globales de cámaras meteorológicas y viales.
abstract final class GlobalCameraNetwork {
  static const _ttl = Duration(minutes: 10);
  static final Map<String, ({List<_RawGlobalCam> cams, DateTime at})> _cache = {};

  static String? _regionFor(double lat, double lon) {
    if (lat >= 32.0 && lat <= 42.5 && lon >= -125.0 && lon <= -114.0) return 'alertca';
    if (lat >= 51.2 && lat <= 51.8 && lon >= -0.6 && lon <= 0.4) return 'tfl';
    if (lat >= 45.4 && lat <= 49.1 && lon >= -124.8 && lon <= -116.8) return 'wsdot';
    if (lat >= 59.5 && lat <= 70.2 && lon >= 19.5 && lon <= 31.6) return 'finland';
    if (lat >= -5.5 && lat <= 2.0 && lon >= -82.0 && lon <= -74.5) return 'igepn';
    if (lat >= -48.0 && lat <= -33.0 && lon >= 165.0 && lon <= 180.0) return 'geonet';
    return null;
  }

  /// Mapa: en Colombia devuelve todo el catálogo nacional; fuera, las cercanas.
  static Future<List<Map<String, dynamic>>> discoverForMap(
    double lat,
    double lon, {
    int limit = 60,
    http.Client? sharedClient,
  }) async {
    if (_regionFor(lat, lon) == 'igepn') return IgEpnCameraNetwork.all();
    if (IdeamSocrataClient.isInColombia(lat, lon)) {
      return ColombiaCameraNetwork.all(lat, lon, limit: limit);
    }
    return discoverNear(lat, lon, limit: limit, sharedClient: sharedClient);
  }

  /// Devuelve hasta [limit] cámaras públicas más cercanas a ([lat], [lon]) en formato MapLibre.
  static Future<List<Map<String, dynamic>>> discoverNear(
    double lat,
    double lon, {
    int limit = 40,
    http.Client? sharedClient,
  }) async {
    if (IdeamSocrataClient.isInColombia(lat, lon)) {
      return ColombiaCameraNetwork.discoverNear(lat, lon, limit: limit);
    }
    final region = _regionFor(lat, lon);
    if (region == null) return const [];
    final maxKm = (region == 'geonet' || region == 'igepn') ? 700.0 : 180.0;

    final cached = _cache[region];
    List<_RawGlobalCam> list;
    if (cached != null && DateTime.now().difference(cached.at) < _ttl) {
      list = cached.cams;
    } else {
      final client = sharedClient ?? http.Client();
      try {
        list = await _fetchRegion(client, region);
        if (list.isNotEmpty) _cache[region] = (cams: list, at: DateTime.now());
      } finally {
        if (sharedClient == null) client.close();
      }
    }
    if (list.isEmpty) return const [];

    final ranked = list
        .map((c) => (cam: c, dist: RainEtaCalculator.haversineKm(lat, lon, c.lat, c.lon)))
        .where((x) => x.dist <= maxKm)
        .toList()
      ..sort((a, b) => a.dist.compareTo(b.dist));

    return [
      for (final item in ranked.take(limit))
        {
          'name': item.cam.name,
          'lat': item.cam.lat,
          'lon': item.cam.lon,
          'url': item.cam.url,
          if (item.cam.videoUrl != null) 'videoUrl': item.cam.videoUrl,
          'kind': item.cam.kind,
          'source': item.cam.source,
          'lensLabel': item.cam.lensLabel,
          'bearingCardinal': RainEtaCalculator.bearingCardinal(lat, lon, item.cam.lat, item.cam.lon),
          'distanceKm': double.parse(item.dist.toStringAsFixed(1)),
          'ageMinutes': null,
        },
    ];
  }

  static List<_RawGlobalCam> _fromMaps(List<Map<String, dynamic>> maps) => [
        for (final m in maps)
          (name: '${m['name']}', url: '${m['url']}', videoUrl: null, lat: (m['lat'] as num).toDouble(), lon: (m['lon'] as num).toDouble(), kind: '${m['kind'] ?? 'cielo'}', source: '${m['source'] ?? ''}', lensLabel: '${m['lensLabel'] ?? ''}'),
      ];

  /// Contiene fallos asíncronos del proveedor sin perder el flujo de chat.
  static Future<List<_RawGlobalCam>> _fetchRegion(http.Client client, String region) async {
    try {
      return await (switch (region) {
        'alertca' => _fetchAlertCa(client),
        'igepn' => Future.value(_fromMaps(IgEpnCameraNetwork.all())),
        'tfl' => _fetchTflLondon(client),
        'wsdot' => _fetchWsdot(client),
        'finland' => _fetchFinland(client),
        'geonet' => Future.value(_fromMaps(GeoNetCameraNetwork.all())),
        _ => Future.value(<_RawGlobalCam>[]),
      });
    } on Object {
      return const [];
    }
  }

  static Future<List<_RawGlobalCam>> _fetchAlertCa(http.Client client) async {
    final resp = await client.get(Uri.parse('https://cameras.alertcalifornia.org/public-camera-data/all_cameras-v3.json'), headers: {'User-Agent': 'NanoAI-Mobile/1.0'}).timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) return const [];
    final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List? ?? const [];
    final out = <_RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final p = raw['properties'] as Map?, c = (raw['geometry'] as Map?)?['coordinates'] as List?;
      final id = p?['id']?.toString() ?? '';
      if (id.isEmpty || c == null || c.length < 2) continue;
      final lon = (c[0] as num?)?.toDouble(), lat = (c[1] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      out.add((name: '${p?['name'] ?? id}', url: 'https://cameras.alertcalifornia.org/public-camera-data/$id/latest-frame.jpg', videoUrl: null, lat: lat, lon: lon, kind: 'cielo', source: 'ALERTCalifornia', lensLabel: 'Cámara panorámica HD'));
    }
    return out;
  }

  /// Omite cámaras que TfL marca fuera de servicio y distingue el clip de la foto.
  static Future<List<_RawGlobalCam>> _fetchTflLondon(http.Client client) async {
    final resp = await client.get(Uri.parse('https://api.tfl.gov.uk/Place/Type/JamCam'), headers: {'User-Agent': 'NanoAI-Mobile/1.0', 'Accept': 'application/json'}).timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) return const [];
    final items = jsonDecode(utf8.decode(resp.bodyBytes)) as List? ?? const [];
    final out = <_RawGlobalCam>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final lat = (raw['lat'] as num?)?.toDouble(), lon = (raw['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      String? img, vid;
      var available = true;
      for (final a in (raw['additionalProperties'] as List? ?? const [])) {
        if (a is! Map) continue;
        if (a['key'] == 'available') available = a['value'].toString().toLowerCase() == 'true';
        if (a['key'] == 'imageUrl') img = a['value']?.toString();
        if (a['key'] == 'videoUrl') vid = a['value']?.toString();
      }
      if (!available || img == null || !img.startsWith('https://')) continue;
      final hasVid = vid != null && vid.startsWith('https://');
      out.add((name: '${raw['commonName'] ?? 'TfL JamCam'}', url: img, videoUrl: hasVid ? vid : null, lat: lat, lon: lon, kind: hasVid ? 'video' : 'simm', source: 'TfL London', lensLabel: hasVid ? 'Clip de tráfico (MP4)' : 'JamCam TfL'));
    }
    return out;
  }

  /// WSDOT publica nombres con bytes heredados; los campos de coordenadas y URL son ASCII.
  static Future<List<_RawGlobalCam>> _fetchWsdot(http.Client client) async {
    final resp = await client.get(Uri.parse('https://data.wsdot.wa.gov/travelcenter/Cameras.json'), headers: {'User-Agent': 'NanoAI-Mobile/1.0'}).timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) return const [];
    final feats = (jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true)) as Map)['features'] as List? ?? const [];
    final out = <_RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final a = raw['attributes'] as Map?, g = raw['geometry'] as Map?;
      final img = a?['ImageURL']?.toString() ?? '';
      final x = (g?['x'] as num?)?.toDouble(), y = (g?['y'] as num?)?.toDouble();
      if (!img.startsWith('http') || x == null || y == null) continue;
      final lon = (x / 20037508.34) * 180.0;
      final lat = (180.0 / math.pi) * (2.0 * math.atan(math.exp((y / 20037508.34) * math.pi)) - math.pi / 2.0);
      out.add((name: '${a?['CameraTitle'] ?? 'WSDOT Cam'}', url: img, videoUrl: null, lat: lat, lon: lon, kind: 'simm', source: 'WSDOT', lensLabel: 'Cámara vial/clima WSDOT'));
    }
    return out;
  }

  /// Usa la primera orientación que Digitraffic declara activa en esa estación.
  static Future<List<_RawGlobalCam>> _fetchFinland(http.Client client) async {
    final resp = await client.get(Uri.parse('https://tie.digitraffic.fi/api/weathercam/v1/stations'), headers: {'User-Agent': 'NanoAI-Mobile/1.0', 'Accept': 'application/json'}).timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) return const [];
    final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List? ?? const [];
    final out = <_RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final p = raw['properties'] as Map?, c = (raw['geometry'] as Map?)?['coordinates'] as List?;
      final id = p?['id']?.toString() ?? '';
      if (id.isEmpty || c == null || c.length < 2) continue;
      final preset = (p?['presets'] as List? ?? const []).whereType<Map>()
          .where((v) => v['inCollection'] == true && RegExp(r'^C\d+$').hasMatch('${v['id']}')).firstOrNull;
      if (preset == null) continue;
      final lon = (c[0] as num?)?.toDouble(), lat = (c[1] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      out.add((name: '${p?['name'] ?? id}', url: 'https://weathercam.digitraffic.fi/${preset['id']}.jpg', videoUrl: null, lat: lat, lon: lon, kind: 'cielo', source: 'Digitraffic FI', lensLabel: 'Cámara meteorológica HD'));
    }
    return out;
  }
}
