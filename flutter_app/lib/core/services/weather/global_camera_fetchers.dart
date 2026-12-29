// global_camera_fetchers.dart — Descargadores HTTP regionales de cámaras públicas globales.
//
// QUÉ HACE: Consulta y normaliza las APIs abiertas sin clave de ALERTCalifornia, TfL London,
// WSDOT (Washington) y Digitraffic Finlandia (con cabecera `Digitraffic-User` + `gzip`).
// CÓMO FUNCIONA: Mapea cada respuesta GeoJSON/JSON al registro `RawGlobalCam` con timeout de 6 s
// y conversión Web Mercator -> WGS84 para WSDOT.
// POR QUÉ EXISTE: Separa los adaptadores de red por proveedor de la caché y el ranking
// geográfico de `GlobalCameraNetwork` (SRP, ambos archivos `< 150` líneas).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// Registro interno normalizado de cámara pública global antes de rankear por distancia.
typedef RawGlobalCam = ({
  String name,
  String url,
  String? videoUrl,
  double lat,
  double lon,
  String kind,
  String source,
  String lensLabel,
});

/// Adaptadores HTTP para proveedores regionales abiertos de cámaras meteorológicas y viales.
abstract final class GlobalCameraFetchers {
  static const _timeout = Duration(seconds: 6);
  static const _ua = 'NanoAI-Mobile/1.0';

  /// ALERTCalifornia: catálogo GeoJSON v3 de cámaras panorámicas HD en California.
  static Future<List<RawGlobalCam>> fetchAlertCa(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://cameras.alertcalifornia.org/public-camera-data/all_cameras-v3.json'),
          headers: {'User-Agent': _ua},
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final p = raw['properties'] as Map?;
      final c = (raw['geometry'] as Map?)?['coordinates'] as List?;
      final id = p?['id']?.toString() ?? '';
      if (id.isEmpty || c == null || c.length < 2) continue;
      final lon = (c[0] as num?)?.toDouble();
      final lat = (c[1] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      out.add((
        name: '${p?['name'] ?? id}',
        url: 'https://cameras.alertcalifornia.org/public-camera-data/$id/latest-frame.jpg',
        videoUrl: null,
        lat: lat,
        lon: lon,
        kind: 'cielo',
        source: 'ALERTCalifornia',
        lensLabel: 'Cámara panorámica HD',
      ));
    }
    return out;
  }

  /// TfL London: omite cámaras fuera de servicio y distingue el clip MP4 de la foto fija.
  static Future<List<RawGlobalCam>> fetchTflLondon(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://api.tfl.gov.uk/Place/Type/JamCam'),
          headers: {'User-Agent': _ua, 'Accept': 'application/json'},
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final items = jsonDecode(utf8.decode(resp.bodyBytes)) as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final lat = (raw['lat'] as num?)?.toDouble();
      final lon = (raw['lon'] as num?)?.toDouble();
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
      out.add((
        name: '${raw['commonName'] ?? 'TfL JamCam'}',
        url: img,
        videoUrl: hasVid ? vid : null,
        lat: lat,
        lon: lon,
        kind: hasVid ? 'video' : 'simm',
        source: 'TfL London',
        lensLabel: hasVid ? 'Clip de tráfico (MP4)' : 'JamCam TfL',
      ));
    }
    return out;
  }

  /// WSDOT publica nombres con bytes heredados; convierte Web Mercator (EPSG:3857) a WGS84.
  static Future<List<RawGlobalCam>> fetchWsdot(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://data.wsdot.wa.gov/travelcenter/Cameras.json'),
          headers: {'User-Agent': _ua},
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final feats =
        (jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true)) as Map)['features'] as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final a = raw['attributes'] as Map?;
      final g = raw['geometry'] as Map?;
      final img = a?['ImageURL']?.toString() ?? '';
      final x = (g?['x'] as num?)?.toDouble();
      final y = (g?['y'] as num?)?.toDouble();
      if (!img.startsWith('http') || x == null || y == null) continue;
      final lon = (x / 20037508.34) * 180.0;
      final lat = (180.0 / math.pi) * (2.0 * math.atan(math.exp((y / 20037508.34) * math.pi)) - math.pi / 2.0);
      out.add((
        name: '${a?['CameraTitle'] ?? 'WSDOT Cam'}',
        url: img,
        videoUrl: null,
        lat: lat,
        lon: lon,
        kind: 'simm',
        source: 'WSDOT',
        lensLabel: 'Cámara vial/clima WSDOT',
      ));
    }
    return out;
  }

  /// Digitraffic Finlandia exige `Digitraffic-User` y `Accept-Encoding: gzip` (evita HTTP 406).
  static Future<List<RawGlobalCam>> fetchFinland(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://tie.digitraffic.fi/api/weathercam/v1/stations'),
          headers: {
            'User-Agent': _ua,
            'Digitraffic-User': _ua,
            'Accept': 'application/json',
            'Accept-Encoding': 'gzip',
          },
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in feats) {
      if (raw is! Map) continue;
      final p = raw['properties'] as Map?;
      final c = (raw['geometry'] as Map?)?['coordinates'] as List?;
      final id = p?['id']?.toString() ?? '';
      if (id.isEmpty || c == null || c.length < 2) continue;
      final preset = (p?['presets'] as List? ?? const [])
          .whereType<Map>()
          .where((v) => v['inCollection'] == true && RegExp(r'^C\d+$').hasMatch('${v['id']}'))
          .firstOrNull;
      if (preset == null) continue;
      final lon = (c[0] as num?)?.toDouble();
      final lat = (c[1] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      out.add((
        name: '${p?['name'] ?? id}',
        url: 'https://weathercam.digitraffic.fi/${preset['id']}.jpg',
        videoUrl: null,
        lat: lat,
        lon: lon,
        kind: 'cielo',
        source: 'Digitraffic FI',
        lensLabel: 'Cámara meteorológica HD',
      ));
    }
    return out;
  }
}
