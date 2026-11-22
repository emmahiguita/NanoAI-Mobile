import 'dart:convert';
import 'package:http/http.dart' as http;

/// Geocodificación inversa ligera con OpenStreetMap (Nominatim) para convertir
/// coordenadas GPS en barrio, ciudad y país reales sin API keys de pago.
abstract final class OsmReverseGeocoder {
  static final _cache = <String, String>{};

  /// Resuelve una etiqueta legible desde `lat` y `lon`, o `null` si falla la red.
  static Future<String?> resolve(double lat, double lon) async {
    final key = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final client = http.Client();
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': lat.toStringAsFixed(6),
      'lon': lon.toStringAsFixed(6),
      'accept-language': 'es',
    });
    try {
      final resp = await client
          .get(uri, headers: const {'User-Agent': 'NanoMobile/1.0'})
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200 || resp.bodyBytes.length > 256000) return null;
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final addr = data['address'] as Map<String, dynamic>?;
      if (addr == null) return null;
      final parts = <String>[
        for (final k in const ['suburb', 'neighbourhood', 'city', 'town', 'village', 'state', 'country'])
          if (addr[k] is String && (addr[k] as String).trim().isNotEmpty)
            (addr[k] as String).trim(),
      ];
      if (parts.isEmpty) return null;
      final label = parts.take(3).join(', ');
      if (_cache.length >= 12) _cache.remove(_cache.keys.first);
      _cache[key] = label;
      return label;
    } on Object {
      return null;
    } finally {
      client.close();
    }
  }
}
