// siata_sector_resolver.dart — Resolvedor de sectores locales y municipios desde texto libre.
// QUÉ HACE: Detecta si el usuario preguntó por un sector o municipio específico (p. ej. Bello,
//           Envigado, Robledo, Poblado o una ciudad externa) sin depender de un modelo LLM.
// CÓMO FUNCIONA: Normaliza tildes, busca coincidencia exacta por palabra más larga en el catálogo
//                del Valle de Aburrá y usa geocodificación Open-Meteo solo si menciona otra ciudad.
// POR QUÉ EXISTE: Permite pedir la cámara y el clima de cualquier sector manteniendo prioridad
//                 absoluta por el GPS del usuario cuando no se especifica destino (< 115 líneas).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'siata_live_models.dart';

/// Sector o ciudad resuelta desde el mensaje del usuario.
class ResolvedWeatherSector {
  const ResolvedWeatherSector({
    required this.name,
    required this.lat,
    required this.lon,
    required this.inValleDeAburra,
  });

  final String name;
  final double lat;
  final double lon;
  final bool inValleDeAburra;
}

/// Catálogo y resolvedor determinista de sectores del Valle de Aburrá y ciudades en texto.
abstract final class SiataSectorResolver {
  static const Map<String, ({String name, double lat, double lon})> _localSectors = {
    'san antonio de prado': (name: 'San Antonio de Prado', lat: 6.1855, lon: -75.6540),
    'san sebastian de palmitas': (name: 'San Sebastián de Palmitas', lat: 6.3422, lon: -75.6914),
    'medellin occidente': (name: 'Medellín Occidente', lat: 6.2580, lon: -75.6120),
    'medellin oriente': (name: 'Medellín Oriente', lat: 6.2350, lon: -75.5450),
    'medellin centro': (name: 'Medellín Centro', lat: 6.2442, lon: -75.5812),
    'santo domingo': (name: 'Santo Domingo', lat: 6.2980, lon: -75.5440),
    'san cristobal': (name: 'San Cristóbal', lat: 6.2780, lon: -75.6350),
    'santa elena': (name: 'Santa Elena', lat: 6.2090, lon: -75.4990),
    'buenos aires': (name: 'Buenos Aires', lat: 6.2410, lon: -75.5555),
    'la estrella': (name: 'La Estrella', lat: 6.1577, lon: -75.6432),
    'el poblado': (name: 'El Poblado', lat: 6.2088, lon: -75.5670),
    'san javier': (name: 'San Javier', lat: 6.2565, lon: -75.6165),
    'copacabana': (name: 'Copacabana', lat: 6.3463, lon: -75.5089),
    'girardota': (name: 'Girardota', lat: 6.3767, lon: -75.4483),
    'palmitas': (name: 'San Sebastián de Palmitas', lat: 6.3422, lon: -75.6914),
    'laureles': (name: 'Laureles · Estadio', lat: 6.2465, lon: -75.5955),
    'aranjuez': (name: 'Aranjuez', lat: 6.2805, lon: -75.5615),
    'castilla': (name: 'Castilla', lat: 6.2930, lon: -75.5735),
    'manrique': (name: 'Manrique', lat: 6.2745, lon: -75.5520),
    'guayabal': (name: 'Guayabal', lat: 6.2195, lon: -75.5865),
    'envigado': (name: 'Envigado', lat: 6.1759, lon: -75.5917),
    'sabaneta': (name: 'Sabaneta', lat: 6.1515, lon: -75.6166),
    'robledo': (name: 'Robledo', lat: 6.2795, lon: -75.5900),
    'poblado': (name: 'El Poblado', lat: 6.2088, lon: -75.5670),
    'estadio': (name: 'Laureles · Estadio', lat: 6.2465, lon: -75.5955),
    'barbosa': (name: 'Barbosa', lat: 6.4381, lon: -75.3314),
    'itagui': (name: 'Itagüí', lat: 6.1846, lon: -75.5991),
    'caldas': (name: 'Caldas', lat: 6.0911, lon: -75.6357),
    'belen': (name: 'Belén', lat: 6.2305, lon: -75.5990),
    'bello': (name: 'Bello', lat: 6.3373, lon: -75.5579),
  };

  static final RegExp _selfFocusRegex = RegExp(
    r'\b(?:mi\s+ubicaci[oó]n|mi\s+sector|aqu[ií]|cerca\s+de\s+m[ií]|m[aá]s\s+cercana)\b',
    caseSensitive: false,
  );
  static final RegExp _externalPlaceRegex = RegExp(
    r'(?:\ben\s+|\bde\s+)([a-záéíóúñ\s]{3,28})$',
    caseSensitive: false,
  );

  static String _normalize(String s) => s
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');

  /// Detecta un sector del Valle de Aburrá mencionado en [prompt], o `null` si apunta al GPS.
  static ResolvedWeatherSector? matchLocalSector(String prompt) {
    final norm = _normalize(prompt.trim());
    for (final entry in _localSectors.entries) {
      if (RegExp(r'\b' + RegExp.escape(entry.key) + r'\b').hasMatch(norm)) {
        final v = entry.value;
        return ResolvedWeatherSector(name: v.name, lat: v.lat, lon: v.lon, inValleDeAburra: true);
      }
    }
    return null;
  }

  /// Resuelve un sector local o una ciudad externa (`en <ciudad>`); `null` significa usar GPS.
  static Future<ResolvedWeatherSector?> resolveFromPrompt(String prompt) async {
    final local = matchLocalSector(prompt);
    if (local != null) return local;
    if (_selfFocusRegex.hasMatch(prompt)) return null;
    final clean = prompt.trim().replaceAll(RegExp(r'[?!.,]+$'), '');
    final m = _externalPlaceRegex.firstMatch(clean);
    if (m == null) return null;
    final place = m.group(1)?.trim() ?? '';
    final nPlace = _normalize(place);
    if (place.length < 3 || nPlace.contains('vivo') || nPlace.contains('cielo') || nPlace.contains('tiempo')) {
      return null;
    }

    final client = http.Client();
    try {
      final uri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(place)}&count=1&language=es&format=json',
      );
      final resp = await client.get(uri).timeout(const Duration(seconds: 3));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      final results = (decoded is Map<String, dynamic> ? decoded['results'] : null) as List<dynamic>?;
      if (results == null || results.isEmpty) return null;
      final p = results.first as Map<String, dynamic>;
      final lat = (p['latitude'] as num?)?.toDouble();
      final lon = (p['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      final lbl = [p['name'], p['admin1']].where((e) => e != null && '$e'.trim().isNotEmpty).join(', ');
      return ResolvedWeatherSector(
        name: lbl.isEmpty ? place : lbl,
        lat: lat,
        lon: lon,
        inValleDeAburra: SiataZoneCatalog.isInValleDeAburra(lat, lon),
      );
    } on Object {
      return null;
    } finally {
      client.close();
    }
  }
}
