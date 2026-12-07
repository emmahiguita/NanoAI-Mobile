// rain_eta_calculator.dart — Algoritmo físico de llegada de lluvia (ETA) y cámara SIATA en vivo.
// QUÉ HACE: Estima en minutos cuándo llegará la lluvia a la ubicación del usuario usando
//           advección real (pluviómetros SIATA activos a barlovento + viento 700 hPa) y
//           respaldo numérico Open-Meteo `minutely_15`, emparejando la cámara más cercana.
// CÓMO FUNCIONA: Calcula distancias Haversine, rumbo geográfico y proyección en cono de ±42°
//                contra el viento en altura (700 hPa), validando frescura de cámaras (<= 30 min).
// POR QUÉ EXISTE: Entrega ETA meteorológico real y evidencia visual verificable (< 200 líneas).
library;

import 'dart:math' as math;

import 'rain_eta_models.dart';
import 'rain_sector_trajectory.dart';

export 'rain_eta_models.dart';

/// Motor físico de estimación de llegada de lluvia y selección de cámara de cielo real.
abstract final class RainEtaCalculator {
  /// Calcula ETA real combinando advección cross-track (700/850 hPa + SIATA) y `minutely_15`.
  static RainEtaResult compute({
    required double userLat,
    required double userLon,
    required Map<String, dynamic> pluviosGeo,
    required Map<String, int> freshCameraAges,
    List<SiataSkyCamera>? cameras,
    double? wind700Kmh,
    double? wind700FromDeg,
    double? wind850Kmh,
    double? wind850FromDeg,
    List<double>? minutely15Rain,
    List<String>? minutely15Times,
  }) {
    final camList = cameras ?? SiataSkyCameraCatalog.skyCameras;
    final steer = RainSectorTrajectory.blendSteeringWind(
      w700Spd: wind700Kmh, w700FromDeg: wind700FromDeg, w850Spd: wind850Kmh, w850FromDeg: wind850FromDeg,
    );
    final feats = pluviosGeo['features'] as List<dynamic>? ?? const [];
    Map<String, dynamic>? localRain, upwindCell, maxCell;
    var bestLocalD = double.infinity, bestEta = 999999, maxRain = 0.0;
    double bestUpwindDist = 0, bestUpwindBearing = 0;

    for (final raw in feats) {
      if (raw is! Map<String, dynamic>) continue;
      final coords = (raw['geometry'] as Map<String, dynamic>?)?['coordinates'] as List<dynamic>?;
      final props = raw['properties'] as Map<String, dynamic>?;
      if (coords == null || coords.length < 2 || props == null) continue;
      final rain = (props['rain15m'] as num?)?.toDouble() ?? 0.0;
      if (rain < 0.2) continue;
      final sLon = (coords[0] as num).toDouble(), sLat = (coords[1] as num).toDouble();
      final distKm = haversineKm(userLat, userLon, sLat, sLon);
      if (rain > maxRain) {
        maxRain = rain;
        maxCell = {'lat': sLat, 'lon': sLon, 'rain': rain, 'name': '${props['nombre'] ?? 'Zona activa'}'};
      }
      if (distKm <= 2.2 && distKm < bestLocalD) {
        bestLocalD = distKm;
        localRain = {'lat': sLat, 'lon': sLon, 'rain': rain, 'name': '${props['nombre'] ?? 'tu zona'}'};
      } else if (distKm > 2.2 && distKm <= 24.0 && steer != null) {
        final brg = bearingDeg(userLat, userLon, sLat, sLon);
        final diff = _angleDiff(brg, steer.fromDeg);
        final crossKm = distKm * math.sin(_rad(diff));
        final alongKm = distKm * math.cos(_rad(diff));
        if (diff <= 38.0 && crossKm <= 6.5 && alongKm > 0) {
          final eta = (alongKm / math.max(6.0, steer.speedKmh) * 60.0).round().clamp(5, 120);
          if (eta < bestEta) {
            bestEta = eta; bestUpwindDist = distKm; bestUpwindBearing = brg;
            upwindCell = {'lat': sLat, 'lon': sLon, 'rain': rain, 'name': '${props['nombre'] ?? 'sector cercano'}'};
          }
        }
      }
    }

    if (localRain != null) {
      final r = localRain['rain'] as double, nm = localRain['name'] as String;
      final traj = RainSectorTrajectory.buildTrajectory(lat: userLat, lon: userLon, steerFromDeg: steer?.fromDeg, steerSpdKmh: steer?.speedKmh, activeSourceStation: nm);
      return RainEtaResult(
        status: 'raining_now', etaMinutes: 0, distanceKm: bestLocalD, rain15m: r, sourceStation: nm,
        entrySector: traj?.entrySector, trajectorySummary: traj?.summary,
        summary: 'Lloviendo ahora en tu zona (${r.toStringAsFixed(1)} mm/15m · $nm)',
        liveCamera: _pickCamera(userLat, userLon, camList, freshCameraAges, 'Tu sector · lluvia activa cerca de $nm'),
      );
    }

    if (upwindCell != null) {
      final r = upwindCell['rain'] as double, nm = upwindCell['name'] as String;
      final arr = _clockInMinutes(bestEta);
      final traj = RainSectorTrajectory.buildTrajectory(lat: userLat, lon: userLon, steerFromDeg: steer?.fromDeg, steerSpdKmh: steer?.speedKmh, activeSourceStation: nm, isApproaching: true);
      return RainEtaResult(
        status: 'approaching', etaMinutes: bestEta, distanceKm: bestUpwindDist, rain15m: r, sourceStation: nm,
        entrySector: traj?.entrySector, trajectorySummary: traj?.summary, arrivalClock: arr,
        summary: 'Lluvia acercándose por ${traj?.entrySector ?? _cardinal(bestUpwindBearing)} en ~$bestEta min (~$arr · ${bestUpwindDist.toStringAsFixed(1)} km · ${r.toStringAsFixed(1)} mm)',
        liveCamera: _pickCamera(userLat, userLon, camList, freshCameraAges, 'Tu sector · nube acercándose ($nm)'),
      );
    }

    if (minutely15Rain != null) {
      for (var i = 0; i < minutely15Rain.length; i++) {
        if (minutely15Rain[i] >= 0.1) {
          var run = 0;
          var peakMm = minutely15Rain[i];
          for (var j = i; j < minutely15Rain.length && minutely15Rain[j] >= 0.1; j++) {
            run++;
            if (minutely15Rain[j] > peakMm) peakMm = minutely15Rain[j];
          }
          final mins = i == 0 ? 10 : i * 15, durMin = run * 15;
          final hhmm = (minutely15Times != null && i < minutely15Times.length && minutely15Times[i].contains('T'))
              ? minutely15Times[i].split('T').last : _clockInMinutes(mins);
          final traj = RainSectorTrajectory.buildTrajectory(lat: userLat, lon: userLon, steerFromDeg: steer?.fromDeg, steerSpdKmh: steer?.speedKmh);
          return RainEtaResult(
            status: 'forecast_soon', etaMinutes: mins, rain15m: peakMm, durationMinutes: durMin, arrivalClock: hhmm,
            entrySector: traj?.entrySector, trajectorySummary: traj?.summary,
            summary: 'Lluvia prevista en ~$mins min ($hhmm · duración ~$durMin min · pico ${peakMm.toStringAsFixed(1)} mm)${traj != null ? ' · entraría por ${traj.entrySector}' : ''}',
            liveCamera: _pickCamera(userLat, userLon, camList, freshCameraAges, 'Cámara más cercana a este sector'),
          );
        }
      }
    }

    final offNm = maxCell == null ? null : '${maxCell['name']} (${maxRain.toStringAsFixed(1)} mm)';
    final traj = RainSectorTrajectory.buildTrajectory(lat: userLat, lon: userLon, steerFromDeg: steer?.fromDeg, steerSpdKmh: steer?.speedKmh, hasOffTrackRain: maxCell != null, offTrackStation: offNm);
    final ctx = maxCell != null ? 'Cámara más cercana · foco activo ${maxCell['name']} (${maxRain.toStringAsFixed(1)} mm)' : 'Cámara más cercana a este sector';
    return RainEtaResult(
      status: 'clear', entrySector: traj?.entrySector, trajectorySummary: traj?.summary,
      summary: maxCell != null ? 'Sin lluvia en tu trayectoria directa (foco en ${maxCell['name']} fuera del corredor)' : 'Sin lluvia acercándose en las próximas 3 h',
      liveCamera: _pickCamera(userLat, userLon, camList, freshCameraAges, ctx),
    );
  }

  static LiveSkyCameraMatch? _pickCamera(
    double lat,
    double lon,
    List<SiataSkyCamera> cameras,
    Map<String, int> freshAges,
    String ctx,
  ) =>
      RainSectorTrajectory.pickBestCamera(lat, lon, cameras, freshAges, ctx);

  /// Calcula el rumbo cardinal desde ([lat1], [lon1]) hacia ([lat2], [lon2]).
  static String bearingCardinal(double lat1, double lon1, double lat2, double lon2) =>
      _cardinal(bearingDeg(lat1, lon1, lat2, lon2));

  static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1), dLon = _rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double bearingDeg(double lat1, double lon1, double lat2, double lon2) {
    final dLon = _rad(lon2 - lon1), y = math.sin(dLon) * math.cos(_rad(lat2));
    final x = math.cos(_rad(lat1)) * math.sin(_rad(lat2)) - math.sin(_rad(lat1)) * math.cos(_rad(lat2)) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  static String _clockInMinutes(int mins) {
    final t = DateTime.now().toUtc().subtract(const Duration(hours: 5)).add(Duration(minutes: mins));
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  static double _angleDiff(double a, double b) { final d = (a - b).abs() % 360; return d > 180 ? 360 - d : d; }
  static double _rad(double d) => d * math.pi / 180.0;
  static String _cardinal(double deg) => const ['Norte', 'Noreste', 'Oriente', 'Sureste', 'Sur', 'Suroeste', 'Occidente', 'Noroeste'][(deg / 45).round() % 8];
}
