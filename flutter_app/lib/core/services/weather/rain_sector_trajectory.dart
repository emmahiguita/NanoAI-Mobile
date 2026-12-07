// rain_sector_trajectory.dart — Vector guía 700/850 hPa y predicción de sector de entrada.
// QUÉ HACE: Combina el viento en altura (700 hPa) y de valle (850 hPa) mediante suma vectorial,
//           proyecta el corredor barlovento -> sotavento y nombra el sector/ladera real por donde
//           entraría y saldría la lluvia.
// CÓMO FUNCIONA: Convierte dirección/rapidez meteorológica a componentes (u, v) ponderadas 70/30,
//                proyecta 7.5 km sobre la esfera terrestre y clasifica laderas del Valle de Aburrá.
// POR QUÉ EXISTE: Responde con precisión por qué sector iniciará la lluvia y hacia dónde avanza (< 150 líneas).
library;

import 'dart:math' as math;

import 'rain_eta_calculator.dart';
import 'siata_live_models.dart';

typedef _AburraSector = ({String name, double lat, double lon});

/// Utilidad física para vector guía de tormentas y trayectoria por sectores del Valle de Aburrá.
abstract final class RainSectorTrajectory {
  static const List<_AburraSector> _sectors = [
    (name: 'Santa Elena / Oriente', lat: 6.2100, lon: -75.5020),
    (name: 'Santo Domingo / Nororiente', lat: 6.2980, lon: -75.5430),
    (name: 'Bello / Norte', lat: 6.3373, lon: -75.5579),
    (name: 'Copacabana / Girardota', lat: 6.3610, lon: -75.4780),
    (name: 'San Cristóbal / Palmitas', lat: 6.2860, lon: -75.6420),
    (name: 'Robledo / Noroccidente', lat: 6.2800, lon: -75.5950),
    (name: 'Laureles / Occidente', lat: 6.2450, lon: -75.6050),
    (name: 'Belén / Altavista', lat: 6.2240, lon: -75.6080),
    (name: 'Centro de Medellín', lat: 6.2476, lon: -75.5658),
    (name: 'El Poblado / Suroriente', lat: 6.2080, lon: -75.5620),
    (name: 'Envigado', lat: 6.1759, lon: -75.5917),
    (name: 'Itagüí', lat: 6.1846, lon: -75.5991),
    (name: 'Sabaneta', lat: 6.1515, lon: -75.6166),
    (name: 'La Estrella', lat: 6.1577, lon: -75.6432),
    (name: 'Caldas / Sur', lat: 6.0911, lon: -75.6357),
    (name: 'San Antonio de Prado', lat: 6.1830, lon: -75.6560),
  ];

  /// Calcula la suma vectorial real 70% viento en altura (700 hPa) + 30% viento de valle (850 hPa).
  static ({double speedKmh, double fromDeg, double toDeg})? blendSteeringWind({
    double? w700Spd,
    double? w700FromDeg,
    double? w850Spd,
    double? w850FromDeg,
  }) {
    final has7 = w700Spd != null && w700FromDeg != null;
    final has8 = w850Spd != null && w850FromDeg != null;
    if (!has7 && !has8) return null;
    if (has7 && !has8) {
      return (speedKmh: w700Spd, fromDeg: w700FromDeg % 360, toDeg: (w700FromDeg + 180) % 360);
    }
    if (!has7 && has8) {
      return (speedKmh: w850Spd, fromDeg: w850FromDeg % 360, toDeg: (w850FromDeg + 180) % 360);
    }
    // Convierte dirección "desde donde viene" a vector hacia donde empuja la nube.
    final to7 = ((w700FromDeg! + 180) % 360) * math.pi / 180.0;
    final to8 = ((w850FromDeg! + 180) % 360) * math.pi / 180.0;
    final vx = 0.70 * w700Spd! * math.sin(to7) + 0.30 * w850Spd! * math.sin(to8);
    final vy = 0.70 * w700Spd * math.cos(to7) + 0.30 * w850Spd * math.cos(to8);
    final spd = math.sqrt(vx * vx + vy * vy);
    final toDeg = (math.atan2(vx, vy) * 180.0 / math.pi + 360.0) % 360.0;
    final fromDeg = (toDeg + 180.0) % 360.0;
    return (speedKmh: spd, fromDeg: fromDeg, toDeg: toDeg);
  }

  /// Proyecta un punto sobre la esfera terrestre a [distKm] siguiendo el rumbo [bearingDeg].
  static ({double lat, double lon}) projectPoint(double lat, double lon, double bearingDeg, double distKm) {
    const r = 6371.0;
    final d = distKm / r;
    final brg = bearingDeg * math.pi / 180.0;
    final lat1 = lat * math.pi / 180.0;
    final lon1 = lon * math.pi / 180.0;
    final lat2 = math.asin(math.sin(lat1) * math.cos(d) + math.cos(lat1) * math.sin(d) * math.cos(brg));
    final lon2 = lon1 + math.atan2(math.sin(brg) * math.sin(d) * math.cos(lat1), math.cos(d) - math.sin(lat1) * math.sin(lat2));
    return (lat: lat2 * 180.0 / math.pi, lon: lon2 * 180.0 / math.pi);
  }

  /// Identifica la ladera/sector más cercano dentro del Valle de Aburrá o null fuera de él.
  static String? sectorNameFor(double lat, double lon) {
    if (!SiataZoneCatalog.isInValleDeAburra(lat, lon)) return null;
    var best = _sectors.first;
    var bestD = double.infinity;
    for (final s in _sectors) {
      final dLat = lat - s.lat;
      final dLon = lon - s.lon;
      final d = dLat * dLat + dLon * dLon;
      if (d < bestD) {
        bestD = d;
        best = s;
      }
    }
    return best.name;
  }

  /// Genera descripción física de por qué sector iniciará la lluvia y hacia dónde se desplaza.
  static ({String entrySector, String exitSector, String summary})? buildTrajectory({
    required double lat,
    required double lon,
    double? steerFromDeg,
    double? steerSpdKmh,
    String? activeSourceStation,
    bool isApproaching = false,
    bool hasOffTrackRain = false,
    String? offTrackStation,
  }) {
    if (steerFromDeg == null) return null;
    final toDeg = (steerFromDeg + 180.0) % 360.0;
    final entryCard = _cardinal(steerFromDeg);
    final exitCard = _cardinal(toDeg);
    final pIn = projectPoint(lat, lon, steerFromDeg, 7.5);
    final pOut = projectPoint(lat, lon, toDeg, 7.5);
    final sIn = sectorNameFor(pIn.lat, pIn.lon);
    final sOut = sectorNameFor(pOut.lat, pOut.lon);
    final entrySector = sIn != null ? '$entryCard ($sIn)' : 'sector $entryCard';
    final exitSector = sOut != null ? '$exitCard ($sOut)' : 'sector $exitCard';
    final spd = (steerSpdKmh ?? 12.0).round();

    String summary;
    if (isApproaching && activeSourceStation != null) {
      summary = 'Iniciaría por $entrySector (lluvia ya en $activeSourceStation) y avanzaría hacia $exitSector a ~$spd km/h';
    } else if (hasOffTrackRain && offTrackStation != null) {
      summary = 'El viento va de $entryCard a $exitCard (~$spd km/h): la lluvia de $offTrackStation pasa por otro corredor; si se forma acá, entraría por $entrySector';
    } else {
      summary = 'Si llueve, entraría por $entrySector y saldría hacia $exitSector a ~$spd km/h';
    }
    return (entrySector: entrySector, exitSector: exitSector, summary: summary);
  }

  /// Elige la cámara SIATA fresca más útil, prefiriendo 16:9 orientada hacia el sector.
  static LiveSkyCameraMatch? pickBestCamera(
    double lat,
    double lon,
    List<SiataSkyCamera> cameras,
    Map<String, int> freshAges,
    String ctx,
  ) {
    final fresh = [
      for (final c in cameras)
        if (freshAges.containsKey(c.url) && (c.kind == 'cielo' || c.kind == 'capa_limite' || c.kind == 'fisheye'))
          (cam: c, dist: RainEtaCalculator.haversineKm(lat, lon, c.lat, c.lon)),
    ];
    if (fresh.isEmpty) return null;
    fresh.sort((a, b) => a.dist.compareTo(b.dist));
    final minAny = fresh.first.dist;
    final pano = fresh.where((e) => (e.cam.kind == 'cielo' || e.cam.kind == 'capa_limite') && e.dist <= 6.5 && e.dist <= minAny + 1.5).toList();
    var picked = fresh.first;
    if (pano.isNotEmpty) {
      final base = pano.first.dist;
      final sameSite = pano.where((e) => e.dist <= base + 0.35).toList();
      sameSite.sort((a, b) => _camViewPenalty(a.cam, lat, lon).compareTo(_camViewPenalty(b.cam, lat, lon)));
      picked = sameSite.first;
    }
    return LiveSkyCameraMatch(
      name: picked.cam.name, url: picked.cam.url, ageMinutes: freshAges[picked.cam.url]!,
      contextLabel: ctx, kind: picked.cam.kind,
      distanceKm: double.parse(picked.dist.toStringAsFixed(1)),
      lat: picked.cam.lat, lon: picked.cam.lon,
      bearingCardinal: RainEtaCalculator.bearingCardinal(lat, lon, picked.cam.lat, picked.cam.lon),
    );
  }

  static double _camViewPenalty(SiataSkyCamera cam, double targetLat, double targetLon) {
    final txt = '${cam.name} ${cam.url}'.toLowerCase();
    final double? az = txt.contains('noroccidente') ? 315.0
        : (txt.contains('nororiente') ? 45.0 : (txt.contains('suroccidente') ? 225.0
        : (txt.contains('suroriente') ? 135.0 : (txt.contains('occidente') ? 270.0 : (txt.contains('oriente') ? 90.0 : null)))));
    if (az == null) return 90.0;
    final d = (az - RainEtaCalculator.bearingDeg(cam.lat, cam.lon, targetLat, targetLon)).abs() % 360;
    return d > 180 ? 360 - d : d;
  }

  static String _cardinal(double deg) => const [
    'Norte',
    'Noreste',
    'Oriente',
    'Sureste',
    'Sur',
    'Suroeste',
    'Occidente',
    'Noroeste',
  ][(deg / 45.0).round() % 8];
}
