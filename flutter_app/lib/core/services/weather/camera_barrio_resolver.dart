// camera_barrio_resolver.dart — Resolvedor de barrio y municipio real de cada cámara SIATA.
// QUÉ HACE: Obtiene el barrio, comuna y municipio exacto donde está instalada una cámara a partir
//           de sus coordenadas `[lat, lon]`, usando caché en RAM para evitar repetir consultas.
// CÓMO FUNCIONA: Consulta Nominatim OpenStreetMap (`/reverse`) con `User-Agent` válido, limpia
//                prefijos administrativos y limita el caché estático a 64 entradas.
// POR QUÉ EXISTE: La API `/fastgeoapi/cameras/` del SIATA no incluye el campo `barrio` (< 75 líneas).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

/// Resuelve y cachea el barrio y municipio exacto de cada cámara meteorológica por coordenada.
abstract final class CameraBarrioResolver {
  static final Map<String, String> _cache = <String, String>{};

  static Future<String?> resolveBarrio(
    http.Client client, {
    required String cameraUrl,
    required double lat,
    required double lon,
  }) async {
    final cached = _cache[cameraUrl];
    if (cached != null) return cached;

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json'
        '&lat=${lat.toStringAsFixed(5)}&lon=${lon.toStringAsFixed(5)}'
        '&zoom=16&accept-language=es',
      );
      final resp = await client.get(
        uri,
        headers: const {'User-Agent': 'NanoAI-Mobile/1.0 (https://nanoai.dev)'},
      ).timeout(const Duration(seconds: 2));
      if (resp.statusCode != 200) return null;

      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      final addr = (decoded is Map<String, dynamic> ? decoded['address'] : null) as Map<String, dynamic>?;
      if (addr == null) return null;

      final rawParts = [
        addr['neighbourhood'] ?? addr['quarter'],
        addr['suburb'] ?? addr['town'] ?? addr['village'],
        addr['city'] ?? addr['municipality'],
      ];
      final clean = <String>[];
      for (final raw in rawParts) {
        if (raw == null) continue;
        final text = '$raw'.replaceFirst('Perímetro Urbano ', '').trim();
        if (text.isNotEmpty && !clean.any((e) => e.toLowerCase() == text.toLowerCase())) {
          clean.add(text);
        }
      }
      if (clean.isEmpty) return null;
      final label = clean.take(3).join(', ');
      if (_cache.length >= 64) _cache.remove(_cache.keys.first);
      _cache[cameraUrl] = label;
      return label;
    } on Object {
      return null;
    }
  }
}
