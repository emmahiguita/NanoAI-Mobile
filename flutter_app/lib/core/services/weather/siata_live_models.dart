// siata_live_models.dart — Modelos de datos en vivo del SIATA y zonas WRF del Valle de Aburrá.
// QUÉ HACE: Define zonas locales WRF, estado del radar SIATA, resumen de sensores y carga JSON
//           compacta para el visor cartográfico y el asistente de Nano.
// CÓMO FUNCIONA: Mapea coordenadas al municipio/zona WRF más cercano, verifica si un punto cae
//                dentro del Valle de Aburrá y serializa GeoJSON limpio hacia el WebView.
// POR QUÉ EXISTE: Desacopla el contrato de datos locales SIATA del cliente HTTP (< 200 líneas).
library;

import 'atmospheric/atmosphere_radar_runner.dart';
import 'multi_db_rain_consensus.dart';
import 'rain_eta_calculator.dart';
import 'rain_probability_engine.dart';

/// Zona oficial de pronóstico WRF publicada por el SIATA en `/data/siata_app/`.
class SiataZone {
  const SiataZone({required this.name, required this.file, required this.lat, required this.lon});

  final String name;
  final String file;
  final double lat;
  final double lon;
}

/// Catálogo geográfico de las 13 zonas WRF y límites del Valle de Aburrá.
abstract final class SiataZoneCatalog {
  static const List<SiataZone> zones = [
    SiataZone(name: 'Medellín Centro', file: 'wrfmedCentro.json', lat: 6.2442, lon: -75.5812),
    SiataZone(name: 'Medellín Occidente', file: 'wrfmedOccidente.json', lat: 6.2580, lon: -75.6120),
    SiataZone(name: 'Medellín Oriente', file: 'wrfmedOriente.json', lat: 6.2350, lon: -75.5450),
    SiataZone(name: 'Bello', file: 'wrfbello.json', lat: 6.3373, lon: -75.5579),
    SiataZone(name: 'Envigado', file: 'wrfenvigado.json', lat: 6.1759, lon: -75.5917),
    SiataZone(name: 'Itagüí', file: 'wrfitagui.json', lat: 6.1846, lon: -75.5991),
    SiataZone(name: 'Sabaneta', file: 'wrfsabaneta.json', lat: 6.1515, lon: -75.6166),
    SiataZone(name: 'La Estrella', file: 'wrflaestrella.json', lat: 6.1577, lon: -75.6432),
    SiataZone(name: 'Caldas', file: 'wrfcaldas.json', lat: 6.0911, lon: -75.6357),
    SiataZone(name: 'Copacabana', file: 'wrfcopacabana.json', lat: 6.3463, lon: -75.5089),
    SiataZone(name: 'Girardota', file: 'wrfgirardota.json', lat: 6.3767, lon: -75.4483),
    SiataZone(name: 'Barbosa', file: 'wrfbarbosa.json', lat: 6.4381, lon: -75.3314),
    SiataZone(name: 'San Sebastián de Palmitas', file: 'wrfpalmitas.json', lat: 6.3422, lon: -75.6914),
  ];

  /// Determina si la coordenada pertenece al área metropolitana del Valle de Aburrá.
  static bool isInValleDeAburra(double lat, double lon) => lat >= 5.90 && lat <= 6.55 && lon >= -75.85 && lon <= -75.15;

  /// Retorna la zona WRF con centroide más cercano a ([lat], [lon]).
  static SiataZone nearestZone(double lat, double lon) {
    var best = zones.first;
    var bestDist = double.infinity;
    for (final z in zones) {
      final dLat = lat - z.lat;
      final dLon = lon - z.lon;
      final d = dLat * dLat + dLon * dLon;
      if (d < bestDist) {
        bestDist = d;
        best = z;
      }
    }
    return best;
  }
}

/// Estado verificado de frescura y cobertura del radar local SIATA.
class SiataRadarStatus {
  const SiataRadarStatus({required this.isFresh, required this.lastFrameTime, required this.ageMinutes, required this.bounds, required this.frames, this.timesAreReceipts = false});

  final bool isFresh;
  final bool timesAreReceipts;
  final String lastFrameTime;
  final int ageMinutes;
  final List<double> bounds; // [west, south, east, north]
  final List<Map<String, String>> frames;

  Map<String, dynamic> toJson() => {'isFresh': isFresh, 'timesAreReceipts': timesAreReceipts, 'lastFrameTime': lastFrameTime, 'ageMinutes': ageMinutes, 'bounds': bounds, 'frames': frames};
}

/// Pronóstico WRF local del SIATA para un municipio o zona de Medellín.
class SiataWrfSummary {
  const SiataWrfSummary({required this.zoneName, required this.updatedAt, required this.tempMin, required this.tempMax, required this.rainPeriods});

  final String zoneName;
  final String updatedAt;
  final String tempMin;
  final String tempMax;
  final Map<String, String> rainPeriods;

  Map<String, dynamic> toJson() => {'zoneName': zoneName, 'updatedAt': updatedAt, 'tempMin': tempMin, 'tempMax': tempMax, 'rainPeriods': rainPeriods};
}

/// Instantánea consolidada en vivo de las redes locales del SIATA.
class SiataSnapshot {
  const SiataSnapshot({
    required this.pluvios,
    required this.niveles,
    required this.estaciones,
    required this.pm25,
    required this.activeCitizenAlerts,
    required this.streamAlertCount,
    required this.maxRain15m,
    required this.nearestTempC,
    required this.nearestHumidity,
    required this.nearestWindKmh,
    required this.nearestPm25,
    required this.wrf,
    required this.radarStatus,
    required this.rainEta,
    required this.liveCameras,
    required this.fetchedAt,
    this.consensus,
    this.analysis,
    this.nearestStreamCamera,
    this.ideamSummary,
    this.radarMotion,
  });

  final Map<String, dynamic> pluvios;
  final Map<String, dynamic> niveles;
  final Map<String, dynamic> estaciones;
  final Map<String, dynamic> pm25;
  final List<dynamic> activeCitizenAlerts;
  final int streamAlertCount;
  final double maxRain15m;
  final double? nearestTempC;
  final double? nearestHumidity;
  final double? nearestWindKmh;
  final double? nearestPm25;
  final SiataWrfSummary? wrf;
  final SiataRadarStatus? radarStatus;
  final RainEtaResult? rainEta;
  final MultiDbRainConsensus? consensus;
  final RainForecastAnalysis? analysis;
  final LiveSkyCameraMatch? nearestStreamCamera;
  final String? ideamSummary;
  final RadarMotionSummary? radarMotion;
  final List<Map<String, dynamic>> liveCameras;
  final DateTime fetchedAt;

  /// Serializa una carga compacta lista para `window.nanoApplySiataData(...)`.
  Map<String, dynamic> toWebPayload() => {
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
    'pluvios': pluvios,
    'niveles': niveles,
    'estaciones': estaciones,
    'pm25': pm25,
    'citizenAlerts': activeCitizenAlerts.length,
    'streamAlerts': streamAlertCount,
    'maxRain15m': maxRain15m,
    'nearestTempC': nearestTempC,
    'nearestHumidity': nearestHumidity,
    'nearestWindKmh': nearestWindKmh,
    'nearestPm25': nearestPm25,
    'wrf': wrf?.toJson(),
    'radar': radarStatus?.toJson(),
    'rainEta': rainEta?.toJson(),
    'consensus': consensus?.toJson(),
    'analysis': analysis?.toJson(),
    'streamCamera': nearestStreamCamera?.toJson(),
    'ideam': ideamSummary,
    'radarMotion': radarMotion?.toJson(),
    'cameras': liveCameras,
  };
}
