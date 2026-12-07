// nano_map_target.dart — Modelo y detector universal de mapas, coordenadas y lugares para Chat.
// QUÉ HACE: Analiza respuestas del asistente o consultas del usuario para detectar coordenadas
//           GPS, enlaces de mapas (Google Maps / OSM / geo:) o referencias geográficas/climáticas.
// CÓMO FUNCIONA: Usa patrones conservadores sin falsos positivos en código/tablas y entrega un
//                [NanoMapTarget] listo para abrir en modal Glass, ventana PiP o app externa.
// POR QUÉ: Desacopla la invocación de mapas de la heurística rígida exclusiva de Medellín/SIATA.
library;

/// Modo de apertura del visor geográfico interactivo.
enum NanoMapMode { weatherRadar, locationExplorer }

/// Destino geográfico verificado para inicializar el visor de mapa del Chat.
class NanoMapTarget {
  const NanoMapTarget({
    required this.label,
    this.latitude,
    this.longitude,
    this.query,
    this.mode = NanoMapMode.locationExplorer,
  });

  final String label;
  final double? latitude;
  final double? longitude;
  final String? query;
  final NanoMapMode mode;

  bool get hasCoordinates => latitude != null && longitude != null;
  bool get isWeatherMode => mode == NanoMapMode.weatherRadar;

  /// URI estándar para abrir la ubicación o búsqueda en Google Maps / app nativa.
  Uri externalMapsUri({double? fallbackLat, double? fallbackLon}) {
    final lat = latitude ?? fallbackLat;
    final lon = longitude ?? fallbackLon;
    if (lat != null && lon != null) {
      final q = label.trim().isNotEmpty
          ? '${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)} ($label)'
          : '${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}';
      return Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': q,
      });
    }
    final search = (query?.trim().isNotEmpty == true ? query! : label).trim();
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': search.isEmpty ? 'mi ubicacion' : search,
    });
  }
}

/// Detector de referencias geográficas, enlaces de mapas y coordenadas en texto de Chat.
abstract final class NanoMapQueryParser {
  static final _mapsUrlRegex = RegExp(
    r'https?://(?:www\.|maps\.)?(?:google\.[a-z.]+/maps|goo\.gl/maps|maps\.app\.goo\.gl|openstreetmap\.org)[^\s)\]]*',
    caseSensitive: false,
  );
  static final _urlCoordsRegex = RegExp(
    r'(?:@|[?&]q=|ll=|mlat=)(-?\d{1,2}\.\d{3,7})[,&](?:mlon=)?(-?\d{1,3}\.\d{3,7})',
  );
  static final _explicitCoordsRegex = RegExp(
    r'(?:coordenadas?|ubicaci[oó]n|lat(?:itud)?|gps)\s*[:=]?\s*(-?\d{1,2}\.\d{3,6})\s*[,;]\s*(?:lon(?:gitud)?\s*[:=]?\s*)?(-?\d{1,3}\.\d{3,6})',
    caseSensitive: false,
  );
  static final _geoUriRegex = RegExp(
    r'geo:(-?\d{1,2}\.\d{3,7}),(-?\d{1,3}\.\d{3,7})',
    caseSensitive: false,
  );
  static final _placeIntentRegex = RegExp(
    r'(?:ubicad[oa]\s+en|situad[oa]\s+en|localizad[oa]\s+en|queda\s+en|est[aá]\s+en\s+(?:la\s+ciudad\s+de\s+|el\s+municipio\s+de\s+)?|direcci[oó]n\s*[:\-]|c[oó]mo\s+llegar\s+a|ruta\s+(?:a|hacia)|mapa\s+de|ver\s+en\s+el\s+mapa\s*:?)\s+([A-ZÁÉÍÓÚÑ0-9][^.,;\n]{2,48})',
    caseSensitive: false,
  );
  static final _weatherMapIntentRegex = RegExp(
    r'\b(?:radar\s+meteorol[oó]gico|mapa\s+del\s+clima|mapa\s+meteorol[oó]gico|radar\s+de\s+lluvia)\b',
    caseSensitive: false,
  );

  /// Extrae un [NanoMapTarget] cuando [text] contiene evidencia geográfica o de radar real.
  static NanoMapTarget? parse(String text) {
    if (text.trim().isEmpty) return null;
    final weatherMode = _weatherMapIntentRegex.hasMatch(text);
    final resolvedMode = weatherMode
        ? NanoMapMode.weatherRadar
        : NanoMapMode.locationExplorer;

    // 1. Esquema geo:lat,lon explícito.
    final geo = _geoUriRegex.firstMatch(text);
    if (geo != null) {
      final lat = double.tryParse(geo.group(1)!);
      final lon = double.tryParse(geo.group(2)!);
      if (_validCoords(lat, lon)) {
        return NanoMapTarget(
          label: weatherMode
              ? 'Radar meteorológico en vivo'
              : 'Coordenadas ${lat!.toStringAsFixed(4)}, ${lon!.toStringAsFixed(4)}',
          latitude: lat,
          longitude: lon,
          mode: resolvedMode,
        );
      }
    }

    // 2. Enlace explícito de Google Maps u OpenStreetMap.
    final urlMatch = _mapsUrlRegex.firstMatch(text);
    if (urlMatch != null) {
      final url = urlMatch.group(0)!;
      final coords = _urlCoordsRegex.firstMatch(url);
      final lat = coords != null ? double.tryParse(coords.group(1)!) : null;
      final lon = coords != null ? double.tryParse(coords.group(2)!) : null;
      final queryParam = Uri.tryParse(url)?.queryParameters['q'] ??
          Uri.tryParse(url)?.queryParameters['query'];
      return NanoMapTarget(
        label: queryParam?.trim().isNotEmpty == true
            ? queryParam!.trim()
            : 'Ubicación en mapa',
        latitude: _validCoords(lat, lon) ? lat : null,
        longitude: _validCoords(lat, lon) ? lon : null,
        query: queryParam,
        mode: resolvedMode,
      );
    }

    // 3. Par de coordenadas etiquetado (GPS / lat, lon).
    final coordMatch = _explicitCoordsRegex.firstMatch(text);
    if (coordMatch != null) {
      final lat = double.tryParse(coordMatch.group(1)!);
      final lon = double.tryParse(coordMatch.group(2)!);
      if (_validCoords(lat, lon)) {
        return NanoMapTarget(
          label: weatherMode
              ? 'Radar meteorológico en vivo'
              : 'Punto ${lat!.toStringAsFixed(4)}, ${lon!.toStringAsFixed(4)}',
          latitude: lat,
          longitude: lon,
          mode: resolvedMode,
        );
      }
    }

    // 4. Referencia de dirección, ciudad o ruta explícita.
    final placeMatch = _placeIntentRegex.firstMatch(text);
    if (placeMatch != null) {
      final place = placeMatch.group(1)!.replaceAll(RegExp(r'[*_`]+'), '').trim();
      if (place.length >= 3) {
        return NanoMapTarget(label: place, query: place, mode: resolvedMode);
      }
    }

    // 5. Solicitud o respuesta de mapa/radar meteorológico en vivo.
    if (weatherMode) {
      return const NanoMapTarget(
        label: 'Mapa meteorológico en vivo',
        mode: NanoMapMode.weatherRadar,
      );
    }

    return null;
  }

  static bool _validCoords(double? lat, double? lon) =>
      lat != null &&
      lon != null &&
      lat >= -90 &&
      lat <= 90 &&
      lon >= -180 &&
      lon <= 180;
}
