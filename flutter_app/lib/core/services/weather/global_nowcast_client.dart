// global_nowcast_client.dart — Nowcasting físico universal fuera del Valle de Aburrá.
// QUÉ HACE: Descarga variables atmosféricas Open-Meteo (CAPE, nubosidad vertical, humedad y
//           vientos guía 700/850 hPa + `minutely_15`) y ejecuta `RainEtaCalculator` y
//           `RainProbabilityEngine` en cualquier ciudad de Colombia o del mundo sin LLM.
// CÓMO FUNCIONA: Cruza lluvia medida IDEAM (si existe) con el vector guía de viento, consenso
//                multi-base y pronóstico cada 15 min.
// POR QUÉ EXISTE: Garantiza la misma inteligencia meteorológica física fuera de Medellín (< 95 líneas).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ideam_socrata_client.dart';
import 'multi_db_rain_consensus.dart';
import 'rain_eta_calculator.dart';
import 'rain_probability_engine.dart';

/// Cliente de nowcasting físico para coordenadas fuera del Valle de Aburrá.
abstract final class GlobalNowcastClient {
  /// Calcula ETA, trayectoria por viento dual, sistema nuboso y probabilidad calibrada.
  static Future<({RainEtaResult eta, RainForecastAnalysis analysis})?> fetch(http.Client client, {required double lat, required double lon, MultiDbRainConsensus? consensus, IdeamRegionSnapshot? ideam}) async {
    try {
      final url =
          'https://api.open-meteo.com/v1/forecast'
          '?latitude=${lat.toStringAsFixed(4)}&longitude=${lon.toStringAsFixed(4)}'
          '&hourly=precipitation_probability,cloud_cover_low,cloud_cover_mid,cloud_cover_high,cape,'
          'relative_humidity_2m,wind_speed_850hPa,wind_direction_850hPa,wind_speed_700hPa,wind_direction_700hPa'
          '&forecast_hours=3&minutely_15=precipitation&forecast_minutely_15=12&timezone=auto';
      final resp = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return null;
      final om = jsonDecode(utf8.decode(resp.bodyBytes));
      if (om is! Map<String, dynamic>) return null;
      final hourly = om['hourly'] as Map<String, dynamic>?;
      final m15 = om['minutely_15'] as Map<String, dynamic>?;
      final w700S = ((hourly?['wind_speed_700hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final w700D = ((hourly?['wind_direction_700hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final w850S = ((hourly?['wind_speed_850hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final w850D = ((hourly?['wind_direction_850hPa'] as List?)?.firstOrNull as num?)?.toDouble();
      final rh = ((hourly?['relative_humidity_2m'] as List?)?.firstOrNull as num?)?.toDouble();
      final mRain = (m15?['precipitation'] as List?)?.map((e) => (e as num?)?.toDouble() ?? 0.0).toList();
      final mTime = (m15?['time'] as List?)?.map((e) => '$e').toList();

      // Usa todas las estaciones IDEAM con lluvia en ±0.45° para advección barlovento real.
      final rainGeo = ideam != null ? ideam.rainStationsGeoJson : const <String, dynamic>{'type': 'FeatureCollection', 'features': []};

      final eta = RainEtaCalculator.compute(userLat: lat, userLon: lon, pluviosGeo: rainGeo, freshCameraAges: const {}, wind700Kmh: w700S, wind700FromDeg: w700D, wind850Kmh: w850S, wind850FromDeg: w850D, minutely15Rain: mRain, minutely15Times: mTime);
      final analysis = RainProbabilityEngine.compute(eta: eta, maxRain15m: ideam?.rainMm ?? 0.0, consensus: consensus, omHourly: hourly, relativeHumidityPct: rh, ideamRainMm: ideam?.rainMm, ideamStationCount: ideam?.stationCount);
      return (eta: eta, analysis: analysis);
    } on Object {
      return null;
    }
  }
}
