// global_camera_network.dart — Caché, ruteo regional y ranking de cámaras globales.
//
// QUÉ HACE: Expone cámaras públicas meteorológicas y viales en vivo fuera de Colombia
// (California, Londres, Washington, Finlandia, Ecuador, Nueva Zelanda y Hong Kong).
// CÓMO FUNCIONA: Selecciona la red por bbox WGS84, cachea cada región 10 min en memoria y
// delega los descargadores HTTP a `GlobalCameraFetchers`.
// POR QUÉ EXISTE: Mantiene descubrimiento mundial real sin saturar la red ni mezclar parsers
// HTTP con el ranking Haversine (`< 125` líneas, SRP).
library;

import 'package:http/http.dart' as http;

import 'colombia_camera_network.dart';
import 'geonet_camera_network.dart';
import 'global_camera_extra_fetchers.dart';
import 'global_camera_fetchers.dart';
import 'hong_kong_camera_network.dart';
import 'ideam_socrata_client.dart';
import 'igepn_camera_network.dart';
import 'rain_eta_calculator.dart';

/// Cliente on-demand para redes abiertas globales de cámaras meteorológicas y viales.
abstract final class GlobalCameraNetwork {
  static const _ttl = Duration(minutes: 10);
  static final Map<String, ({List<RawGlobalCam> cams, DateTime at})> _cache = {};

  static String? _regionFor(double lat, double lon) {
    if (lat >= 32.0 && lat <= 42.5 && lon >= -125.0 && lon <= -114.0) return 'alertca';
    if (lat >= 51.2 && lat <= 51.8 && lon >= -0.6 && lon <= 0.4) return 'tfl';
    if (lat >= 45.4 && lat <= 49.1 && lon >= -124.8 && lon <= -116.8) return 'wsdot';
    if (lat >= 59.5 && lat <= 70.2 && lon >= 19.5 && lon <= 31.6) return 'finland';
    if (lat >= -5.5 && lat <= 2.0 && lon >= -82.0 && lon <= -74.5) return 'igepn';
    if (lat >= -48.0 && lat <= -33.0 && lon >= 165.0 && lon <= 180.0) return 'geonet';
    if (lat >= 22.0 && lat <= 22.7 && lon >= 113.7 && lon <= 114.6) return 'hko';
    if (lat >= 48.2 && lat <= 60.2 && lon >= -139.2 && lon <= -114.0) return 'drivebc';
    if (lat >= 63.0 && lat <= 66.8 && lon >= -25.0 && lon <= -13.0) return 'iceland';
    if ((lat >= 18.5 && lat <= 22.5 && lon >= -160.5 && lon <= -154.0) ||
        (lat >= 68.0 && lat <= 73.0 && lon >= -162.0 && lon <= -150.0) ||
        lat <= -85.0) {
      return 'noaa_gml';
    }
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
    final maxKm = (region == 'geonet' || region == 'igepn' || region == 'iceland' || region == 'noaa_gml')
        ? 700.0
        : 180.0;

    final cached = _cache[region];
    List<RawGlobalCam> list;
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

  static List<RawGlobalCam> _fromMaps(List<Map<String, dynamic>> maps) => [
        for (final m in maps)
          (
            name: '${m['name']}',
            url: '${m['url']}',
            videoUrl: null,
            lat: (m['lat'] as num).toDouble(),
            lon: (m['lon'] as num).toDouble(),
            kind: '${m['kind'] ?? 'cielo'}',
            source: '${m['source'] ?? ''}',
            lensLabel: '${m['lensLabel'] ?? ''}',
          ),
      ];

  /// Contiene fallos asíncronos del proveedor sin perder el flujo de chat.
  static Future<List<RawGlobalCam>> _fetchRegion(http.Client client, String region) async {
    try {
      return await (switch (region) {
        'alertca' => GlobalCameraFetchers.fetchAlertCa(client),
        'igepn' => Future.value(_fromMaps(IgEpnCameraNetwork.all())),
        'tfl' => GlobalCameraFetchers.fetchTflLondon(client),
        'wsdot' => GlobalCameraFetchers.fetchWsdot(client),
        'finland' => GlobalCameraFetchers.fetchFinland(client),
        'geonet' => Future.value(_fromMaps(GeoNetCameraNetwork.all())),
        'hko' => Future.value(_fromMaps(HongKongCameraNetwork.all())),
        'drivebc' => GlobalCameraExtraFetchers.fetchDriveBc(client),
        'iceland' => GlobalCameraExtraFetchers.fetchIceland(client),
        'noaa_gml' => Future.value(GlobalCameraExtraFetchers.noaaObservatories()),
        _ => Future.value(<RawGlobalCam>[]),
      });
    } on Object {
      return const [];
    }
  }
}
