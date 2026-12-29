// global_camera_extra_fetchers.dart — Descargadores de DriveBC, Islandia y observatorios NOAA.
//
// QUÉ HACE: Consulta y normaliza DriveBC (1,072 cámaras en Columbia Británica, Canadá),
// Vegagerðin (493 cámaras meteorológicas/viales en Islandia) y los 3 observatorios
// atmosféricos base de NOAA GML (Mauna Loa, Utqiaġvik y Polo Sur).
// CÓMO FUNCIONA: Usa `Accept-Encoding: gzip` en DriveBC (evita bloqueos de payload) y filtra
// únicamente cámaras activas y con URL HTTPS directa a JPEG real.
// POR QUÉ EXISTE: Amplía la cobertura mundial real manteniendo `global_camera_fetchers.dart`
// y `global_camera_network.dart` estrictamente `< 200` líneas (SRP).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'global_camera_fetchers.dart';

/// Adaptadores HTTP adicionales y catálogo NOAA GML verificados en vivo (`HTTP 200`).
abstract final class GlobalCameraExtraFetchers {
  static const _timeout = Duration(seconds: 8);
  static const _ua = 'NanoAI-Mobile/1.0';

  /// DriveBC (BC, Canadá): JSON comprimido (`gzip`), filtra `is_on`, `should_appear` y no stale.
  static Future<List<RawGlobalCam>> fetchDriveBc(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://www.drivebc.ca/api/webcams/?format=json'),
          headers: {
            'User-Agent': _ua,
            'Accept': 'application/json',
            'Accept-Encoding': 'gzip',
          },
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final items = jsonDecode(utf8.decode(resp.bodyBytes)) as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      if (raw['is_on'] != true || raw['should_appear'] == false || raw['marked_stale'] == true) {
        continue;
      }
      final coords = (raw['location'] as Map?)?['coordinates'] as List?;
      final imgPath = (raw['links'] as Map?)?['imageDisplay']?.toString() ?? '';
      if (coords == null || coords.length < 2 || imgPath.isEmpty) continue;
      final lon = (coords[0] as num?)?.toDouble();
      final lat = (coords[1] as num?)?.toDouble();
      if (lat == null || lon == null) continue;
      final url = imgPath.startsWith('https://') ? imgPath : 'https://www.drivebc.ca$imgPath';
      out.add((
        name: '${raw['name'] ?? 'DriveBC Cam'}',
        url: url,
        videoUrl: null,
        lat: lat,
        lon: lon,
        kind: 'cielo',
        source: 'DriveBC (Canada)',
        lensLabel: 'Cámara vial/clima DriveBC',
      ));
    }
    return out;
  }

  /// Vegagerðin / IRCA (Islandia): JSON oficial de ~493 cámaras con `Breidd`/`Lengd`/`Slod`.
  static Future<List<RawGlobalCam>> fetchIceland(http.Client client) async {
    final resp = await client
        .get(
          Uri.parse('https://gagnaveita.vegagerdin.is/api/vefmyndavelar2014_1'),
          headers: {
            'User-Agent': _ua,
            'Accept': 'application/json',
            'Accept-Encoding': 'gzip',
          },
        )
        .timeout(_timeout);
    if (resp.statusCode != 200) return const [];
    final items = jsonDecode(utf8.decode(resp.bodyBytes)) as List? ?? const [];
    final out = <RawGlobalCam>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final url = raw['Slod']?.toString() ?? '';
      final lat = (raw['Breidd'] as num?)?.toDouble();
      final lon = (raw['Lengd'] as num?)?.toDouble();
      if (!url.startsWith('https://') || lat == null || lon == null) continue;
      final baseName = '${raw['Myndavel'] ?? 'Vegagerðin'}'.trim();
      final note = '${raw['Skyring'] ?? ''}'.trim();
      final name = note.isNotEmpty && !note.toLowerCase().startsWith(baseName.toLowerCase())
          ? '$baseName · $note'
          : (note.isNotEmpty ? note : baseName);
      out.add((
        name: name,
        url: url,
        videoUrl: null,
        lat: lat,
        lon: lon,
        kind: 'cielo',
        source: 'Vegagerðin (Iceland)',
        lensLabel: 'Cámara meteorológica oficial',
      ));
    }
    return out;
  }

  /// Observatorios atmosféricos base de NOAA GML (sin clave, JPEG directo HTTP 200).
  static List<RawGlobalCam> noaaObservatories() => const [
        (
          name: 'NOAA Mauna Loa Observatory (North)',
          url: 'https://gml.noaa.gov/webdata/mlo/webcam/northcam.jpg',
          videoUrl: null,
          lat: 19.5362,
          lon: -155.5763,
          kind: 'cielo',
          source: 'NOAA GML',
          lensLabel: 'Observatorio atmosférico',
        ),
        (
          name: 'NOAA Barrow Observatory (Utqiaġvik)',
          url: 'https://gml.noaa.gov/webdata/brw/webcam/tower.jpg',
          videoUrl: null,
          lat: 71.3230,
          lon: -156.6114,
          kind: 'cielo',
          source: 'NOAA GML',
          lensLabel: 'Observatorio ártico',
        ),
        (
          name: 'NOAA South Pole Observatory',
          url: 'https://gml.noaa.gov/webdata/spo/webcam/cmdlfullsize.jpg',
          videoUrl: null,
          lat: -89.9970,
          lon: -24.8000,
          kind: 'cielo',
          source: 'NOAA GML',
          lensLabel: 'Observatorio antártico',
        ),
      ];
}
