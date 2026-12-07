// open_meteo_weather_client.dart — Cliente meteorológico real basado en Open-Meteo API.
// QUÉ HACE: Resuelve clima actual (temperatura °C, humedad %, condición WMO y hora) por
//           coordenadas GPS o nombre de ciudad usando Open-Meteo sin requerir API key.
// POR QUÉ: Garantiza que el Chat y los mapas de Nano siempre tengan datos reales verificados
//          incluso cuando wttr.in presenta caídas o timeouts (< 199 líneas).
library;

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ambient_context_service.dart';

/// Cliente HTTP determinista para telemetría meteorológica de Open-Meteo.
class OpenMeteoWeatherClient {
  const OpenMeteoWeatherClient._();

  /// Consulta clima real por coordenadas `"lat,lon"` o por nombre de ciudad.
  static Future<AmbientContext?> fetch(
    String cityOrCoords, {
    String? requestedLabel,
    double? accuracyMeters,
  }) async {
    final client = http.Client();
    try {
      double? lat;
      double? lon;
      String providerArea = requestedLabel ?? cityOrCoords.trim();

      final coordMatch = RegExp(
        r'^(-?\d{1,2}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)$',
      ).firstMatch(cityOrCoords.trim());

      if (coordMatch != null) {
        lat = double.tryParse(coordMatch.group(1)!);
        lon = double.tryParse(coordMatch.group(2)!);
      } else if (cityOrCoords.trim().isNotEmpty) {
        final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
          'name': cityOrCoords.trim(),
          'count': '1',
          'language': 'es',
          'format': 'json',
        });
        final geoResp = await client
            .get(geoUri)
            .timeout(const Duration(seconds: 5));
        if (geoResp.statusCode == 200) {
          final geoJson =
              jsonDecode(utf8.decode(geoResp.bodyBytes)) as Map<String, dynamic>;
          final results = geoJson['results'] as List?;
          if (results != null && results.isNotEmpty) {
            final first = results.first as Map<String, dynamic>;
            lat = (first['latitude'] as num?)?.toDouble();
            lon = (first['longitude'] as num?)?.toDouble();
            final name = '${first['name'] ?? ''}'.trim();
            final country = '${first['country'] ?? ''}'.trim();
            if (name.isNotEmpty) {
              providerArea = country.isNotEmpty ? '$name, $country' : name;
            }
          }
        }
      }

      if (lat == null || lon == null) return null;

      final weatherUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': lat.toStringAsFixed(5),
        'longitude': lon.toStringAsFixed(5),
        'current':
            'temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,cloud_cover,weather_code,wind_speed_10m',
        'timezone': 'auto',
      });
      final resp = await client
          .get(weatherUri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode != 200) return null;

      final json =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>?;
      if (current == null) return null;

      final temp = (current['temperature_2m'] as num?)?.toDouble();
      final feels = (current['apparent_temperature'] as num?)?.toDouble();
      final humidity = (current['relative_humidity_2m'] as num?)?.round();
      final clouds = (current['cloud_cover'] as num?)?.round();
      final rainMm = (current['precipitation'] as num?)?.toDouble();
      final windKmh = (current['wind_speed_10m'] as num?)?.round();
      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      final rawTime = '${current['time'] ?? ''}'.trim();
      if (temp == null || humidity == null) return null;

      final observed = rawTime.contains('T')
          ? rawTime.split('T').last
          : (rawTime.isNotEmpty ? rawTime : 'actual');
      final desc = _wmoDescription(code);
      final tempStr = temp == temp.roundToDouble()
          ? '${temp.round()}'
          : temp.toStringAsFixed(1);
      final details = <String>[
        desc,
        '$tempStr °C${feels != null ? ' (sens. ${feels.round()} °C)' : ''}',
        if (clouds != null) 'nubes $clouds%',
        'humedad $humidity%',
        if (rainMm != null) 'lluvia ${rainMm.toStringAsFixed(1)} mm',
        if (windKmh != null) 'viento $windKmh km/h',
      ].join('; ');
      final resolvedLoc = (requestedLabel?.trim().isNotEmpty == true)
          ? requestedLabel!.trim()
          : (providerArea.isNotEmpty ? providerArea : 'Ubicación actual');

      return AmbientContext(
        location: resolvedLoc,
        weather: details,
        lastUpdated: DateTime.now(),
        source: weatherUri.toString(),
        observationTime: observed,
        providerArea: providerArea.isNotEmpty ? providerArea : resolvedLoc,
        accuracyMeters: accuracyMeters,
      );
    } on Object {
      return null;
    } finally {
      client.close();
    }
  }

  /// Traduce códigos meteorológicos estándar WMO a descripciones claras en español.
  static String _wmoDescription(int code) => switch (code) {
    0 => 'Cielo despejado',
    1 => 'Mayormente despejado',
    2 => 'Parcialmente nublado',
    3 => 'Nublado',
    45 || 48 => 'Niebla',
    51 || 53 || 55 => 'Llovizna',
    61 || 63 || 65 => 'Lluvia',
    66 || 67 => 'Lluvia fría',
    71 || 73 || 75 || 77 => 'Nieve',
    80 || 81 || 82 => 'Chubascos de lluvia',
    95 || 96 || 99 => 'Tormenta eléctrica',
    _ => 'Condiciones variables',
  };
}
