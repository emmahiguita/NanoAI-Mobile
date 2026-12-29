// siata_live_client.dart — Cliente HTTP nativo para redes SIATA, consenso y análisis físico.
// QUÉ HACE: Descarga en paralelo pluviómetros, quebradas, meteorológicas, PM2.5, alertas, WRF,
//           viento 700/850 hPa, CAPE, probabilidad Open-Meteo, consenso 4 modelos, red completa
//           de 97 cámaras SIATA (cielo + quebradas) y análisis visual RGB de la cámara ganadora.
// CÓMO FUNCIONA: Mantiene caché por coordenada (`_cacheByCoord`, TTL 120 s) sin condiciones de
//                carrera y cierra determinísticamente el `http.Client` en `finally`.
// POR QUÉ EXISTE: `geoportal.siata.gov.co/fastgeoapi` no envía CORS; Dart nativo evita proxies.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'atmospheric/atmosphere_radar_runner.dart';
import 'camera_barrio_resolver.dart';
import 'ideam_socrata_client.dart';
import 'multi_db_rain_consensus.dart';
import 'rain_eta_calculator.dart';
import 'rain_probability_engine.dart';
import 'medellin_fixed_cameras.dart';
import 'siata_camera_network.dart';
import 'siata_live_forecast_parser.dart';
import 'siata_live_models.dart';
import 'siata_live_parser.dart';
import 'siata_reflectivity_feed.dart';
import 'simm_medellin_camera_points.dart';
import 'simm_medellin_cameras.dart';
import 'sky_photo_analyzer.dart';

/// Cliente resiliente para telemetría local del Valle de Aburrá, análisis probabilístico y cámaras.
class SiataLiveClient {
  const SiataLiveClient._();

  static const _ttl = Duration(seconds: 120);
  static const _timeout = Duration(seconds: 5);
  static const _geoportal = 'https://geoportal.siata.gov.co/fastgeoapi';
  static const _siataApp = 'https://siata.gov.co/data/siata_app';

  static final Map<String, ({SiataSnapshot snap, DateTime at})> _cacheByCoord = {};
  static final Map<String, Future<SiataSnapshot?>> _inFlightByCoord = {};

  /// Obtiene la instantánea local SIATA + probabilidad real + viento dual + cámaras analizadas.
  static Future<SiataSnapshot?> fetchSnapshot({double lat = 6.2442, double lon = -75.5812, bool forceRefresh = false}) async {
    final zone = SiataZoneCatalog.nearestZone(lat, lon);
    final coordKey = '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';
    final now = DateTime.now();
    final cached = _cacheByCoord[coordKey];
    if (!forceRefresh && cached != null && now.difference(cached.at) < _ttl) {
      return cached.snap;
    }
    final active = _inFlightByCoord[coordKey];
    if (active != null) return active;

    final task = _loadAll(lat, lon, zone);
    _inFlightByCoord[coordKey] = task;
    try {
      final result = await task;
      if (result != null) {
        if (_cacheByCoord.length >= 12) {
          _cacheByCoord.remove(_cacheByCoord.keys.first);
        }
        _cacheByCoord[coordKey] = (snap: result, at: DateTime.now());
      }
      return result;
    } finally {
      _inFlightByCoord.remove(coordKey);
    }
  }

  /// Obtiene solo el barrido oficial de reflectividad para actualizar la animación sin
  /// repetir sensores, cámaras y pronósticos durante cada sondeo de 30 segundos.
  static Future<SiataRadarStatus?> fetchRadarStatus() async {
    final client = http.Client();
    try {
      return await SiataReflectivityFeed.fetch(client);
    } on Object {
      return null;
    } finally {
      client.close();
    }
  }

  /// Carga SIATA, IDEAM, modelos y cámaras en paralelo para una instantánea trazable.
  static Future<SiataSnapshot?> _loadAll(double lat, double lon, SiataZone zone) async {
    final client = http.Client();
    try {
      final omUrl =
          'https://api.open-meteo.com/v1/forecast?latitude=${lat.toStringAsFixed(4)}'
          '&longitude=${lon.toStringAsFixed(4)}'
          '&hourly=precipitation_probability,cloud_cover_low,cloud_cover_mid,cloud_cover_high,cape,'
          'wind_speed_850hPa,wind_direction_850hPa,wind_speed_700hPa,wind_direction_700hPa'
          '&forecast_hours=2&minutely_15=precipitation&forecast_minutely_15=12&timezone=auto';
      final results = await Future.wait<dynamic>([
        _getJson(client, '$_geoportal/geodata/geodataJson/3/pluvios_v2'),
        _getJson(client, '$_geoportal/geodata/geodataJson/2/niveles'),
        _getJson(client, '$_geoportal/geodata/geodataJson/3/tempVient'),
        _getJson(client, '$_geoportal/geodata/geodataJson/1/pm25_minio'),
        _getJson(client, '$_geoportal/alerts/active/citizen'),
        SiataReflectivityFeed.fetch(client),
        _getJson(client, '$_siataApp/${zone.file}'),
        _getJson(client, omUrl),
        SiataCameraNetwork.discoverFresh(client, lat: lat, lon: lon),
        MultiDbRainConsensusClient.fetch(client, lat: lat, lon: lon),
        IdeamSocrataClient.fetchNear(lat, lon, sharedClient: client),
        SimmMedellinCameras.toWebCameras(client, lat, lon),
      ]);

      final parsed = SiataLiveParser.parseCollections(lat: lat, lon: lon, rawPluvios: results[0] as Map<String, dynamic>?, rawNiveles: results[1] as Map<String, dynamic>?, rawTemp: results[2] as Map<String, dynamic>?, rawPm25: results[3] as Map<String, dynamic>?);
      final om = results[7] as Map<String, dynamic>?;
      final hourly = om?['hourly'] as Map<String, dynamic>?;
      final m15 = om?['minutely_15'] as Map<String, dynamic>?;
      final wSpd = ((hourly?['wind_speed_700hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final wDir = ((hourly?['wind_direction_700hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final w850S = ((hourly?['wind_speed_850hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final w850D = ((hourly?['wind_direction_850hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final mRain = (m15?['precipitation'] as List?)?.map((e) => (e as num?)?.toDouble() ?? 0.0).toList();
      final mTime = (m15?['time'] as List?)?.map((e) => '$e').toList();

      final camDiscovery = results[8] as CameraDiscoveryResult;
      final consensus = results[9] as MultiDbRainConsensus?;
      final ideam = results[10] as IdeamRegionSnapshot?;
      var eta = RainEtaCalculator.compute(userLat: lat, userLon: lon, pluviosGeo: parsed.pluvios, freshCameraAges: camDiscovery.freshAges, cameras: camDiscovery.catalog, wind700Kmh: wSpd, wind700FromDeg: wDir, wind850Kmh: w850S, wind850FromDeg: w850D, minutely15Rain: mRain, minutely15Times: mTime);

      SkyVisualDiagnosis? visualDiag;
      if (eta.liveCamera != null) {
        final cam = eta.liveCamera!;
        final extra = await Future.wait<dynamic>([SkyPhotoAnalyzer.analyzeUrl(client, cam.url, kind: cam.kind), if (cam.lat != null && cam.lon != null) CameraBarrioResolver.resolveBarrio(client, cameraUrl: cam.url, lat: cam.lat!, lon: cam.lon!) else Future<String?>.value(null)]);
        visualDiag = extra[0] as SkyVisualDiagnosis?;
        eta = eta.copyWith(
          liveCamera: cam.copyWith(visualAnalysis: visualDiag?.label, barrio: extra[1] as String?),
        );
      }

      final streamPick = camDiscovery.streamCatalog.where((c) => camDiscovery.freshAges.containsKey(c.url)).firstOrNull;
      final nearestStream = streamPick == null
          ? null
          : LiveSkyCameraMatch(
              name: streamPick.name,
              url: streamPick.url,
              ageMinutes: camDiscovery.freshAges[streamPick.url]!,
              contextLabel: 'Monitoreo cercano de quebrada/vía',
              kind: streamPick.kind,
              lat: streamPick.lat,
              lon: streamPick.lon,
              distanceKm: double.parse(RainEtaCalculator.haversineKm(lat, lon, streamPick.lat, streamPick.lon).toStringAsFixed(1)),
              bearingCardinal: RainEtaCalculator.bearingCardinal(lat, lon, streamPick.lat, streamPick.lon),
            );

      final wrf = SiataLiveForecastParser.parseWrf(zone.name, results[6] as Map<String, dynamic>?);
      final analysis = RainProbabilityEngine.compute(eta: eta, consensus: consensus, wrf: wrf, omHourly: hourly, maxRain15m: parsed.maxRain15m, visual: visualDiag, relativeHumidityPct: parsed.nearHum, ideamRainMm: ideam?.rainMm, ideamStationCount: ideam?.stationCount);

      final simmCams = results[11] as List<Map<String, dynamic>>? ?? const [];
      // Capas lentas del SIMM: se usan desde caché y se refrescan en segundo plano.
      final simmPoints = SimmMedellinCameraPoints.cached(lat, lon);
      final radarStatus = results[5] as SiataRadarStatus?;
      final radarMotion = await AtmosphereRadarRunner.analyzeStatus(radarStatus);
      return SiataSnapshot(
        pluvios: parsed.pluvios,
        niveles: parsed.niveles,
        estaciones: parsed.estaciones,
        pm25: parsed.pm25,
        activeCitizenAlerts: results[4] as List<dynamic>? ?? const [],
        streamAlertCount: parsed.streamAlerts,
        maxRain15m: parsed.maxRain15m,
        nearestTempC: parsed.nearTemp,
        nearestHumidity: parsed.nearHum,
        nearestWindKmh: parsed.nearWind,
        nearestPm25: parsed.nearPm25,
        wrf: wrf,
        radarStatus: radarStatus,
        radarMotion: radarMotion,
        rainEta: eta,
        consensus: consensus,
        analysis: analysis,
        nearestStreamCamera: nearestStream,
        ideamSummary: ideam?.summary,
        liveCameras: [...SiataCameraNetwork.toWebCameras(camDiscovery, lat, lon), ...simmCams, ...simmPoints, ...MedellinFixedCameras.toWebCameras()],
        fetchedAt: DateTime.now(),
      );
    } on Object {
      return null;
    } finally {
      client.close();
    }
  }

  static Future<dynamic> _getJson(http.Client client, String url) async {
    try {
      final resp = await client.get(Uri.parse(url)).timeout(_timeout);
      if (resp.statusCode != 200) return null;
      return jsonDecode(utf8.decode(resp.bodyBytes));
    } on Object {
      return null;
    }
  }
}
