// rain_probability_engine.dart — Motor probabilístico y físico de lluvia, nubes y viento dual.
// QUÉ HACE: Calcula una probabilidad real de lluvia (0–100%), clasifica el tipo físico de
//           nubosidad (Cumulonimbus, Nimbostratus, etc. con CAPE) y traduce la dirección real
//           del viento en altura (700 hPa) y valle (850 hPa) sin usar modelos LLM.
// CÓMO FUNCIONA: Pondera hasta 5 fuentes independientes (SIATA advección/sensores, consenso
//                ECMWF/GFS/ICON/MET Norway, Open-Meteo `precipitation_probability`, WRF SIATA y
//                CAPE + visión real de cámara) normalizando únicamente sobre fuentes disponibles.
// POR QUÉ EXISTE: Entrega pronóstico meteorológico cuantitativo y trazable (< 155 líneas).
library;

import 'dart:math' as math;

import 'multi_db_rain_consensus.dart';
import 'rain_eta_models.dart';
import 'siata_live_models.dart';
import 'sky_photo_analyzer.dart';

/// Resultado cuantitativo de probabilidad de lluvia, sistema nuboso y viento en dos niveles.
class RainForecastAnalysis {
  const RainForecastAnalysis({required this.probabilityPct, required this.probabilityLevel, required this.windSummary, required this.cloudSystem, required this.headline});

  final int probabilityPct;
  final String probabilityLevel;
  final String windSummary;
  final String cloudSystem;
  final String headline;

  Map<String, dynamic> toJson() => {'probabilityPct': probabilityPct, 'probabilityLevel': probabilityLevel, 'windSummary': windSummary, 'cloudSystem': cloudSystem, 'headline': headline};
}

/// Motor físico determinista de probabilidad de lluvia, nubosidad convectiva y viento 700/850 hPa.
abstract final class RainProbabilityEngine {
  /// Fusiona radar/sensores, modelos, WRF, entorno e IDEAM sin presentar IDEAM como sustituto del radar.
  static RainForecastAnalysis compute({required RainEtaResult eta, required double maxRain15m, MultiDbRainConsensus? consensus, SiataWrfSummary? wrf, Map<String, dynamic>? omHourly, SkyVisualDiagnosis? visual, double? relativeHumidityPct, double? ideamRainMm, int? ideamStationCount}) {
    final omProb = _peak(omHourly?['precipitation_probability'], 2);
    final cloudLow = _peak(omHourly?['cloud_cover_low'], 2) ?? 0;
    final cloudMid = _peak(omHourly?['cloud_cover_mid'], 2) ?? 0;
    final cloudHigh = _peak(omHourly?['cloud_cover_high'], 2) ?? 0;
    final cape = _peak(omHourly?['cape'], 2) ?? 0;
    final w700S = _first(omHourly?['wind_speed_700hPa']);
    final w700D = _first(omHourly?['wind_direction_700hPa']);
    final w850S = _first(omHourly?['wind_speed_850hPa']);
    final w850D = _first(omHourly?['wind_direction_850hPa']);

    double wSum = 0, wTotal = 0;
    void addFactor(double score, double weight) {
      wSum += score.clamp(0, 100) * weight;
      wTotal += weight;
    }

    final localScore = switch (eta.status) {
      'raining_now' => 98.0,
      'approaching' => 72.0 + math.min(22.0, (eta.rain15m ?? 0) * 6.0),
      'forecast_soon' => 62.0,
      _ => maxRain15m >= 0.5 ? 30.0 : 8.0,
    };
    addFactor(localScore, 0.28);

    if (consensus != null && consensus.totalModels > 0) {
      addFactor((consensus.agreeingRainModels / consensus.totalModels) * 100.0, 0.30);
    }
    if (omProb != null) addFactor(omProb, 0.20);
    if (wrf != null) {
      final periodKey = currentColombiaWrfPeriod().key;
      final raw = (wrf.rainPeriods[periodKey] ?? wrf.rainPeriods.values.firstOrNull ?? '').toUpperCase();
      final wrfScore = raw.contains('ALTA') ? 85.0 : (raw.contains('MEDIA') ? 55.0 : 20.0);
      addFactor(wrfScore, 0.12);
    }
    if (ideamRainMm != null) {
      // IDEAM aporta una observación terrestre independiente; su peso no sustituye al radar.
      final ideamScore = ideamRainMm >= 0.5 ? 92.0 : (ideamRainMm >= 0.2 ? 75.0 : (ideamRainMm > 0 ? 50.0 : 5.0));
      addFactor(ideamScore, ideamStationCount != null && ideamStationCount > 1 ? 0.14 : 0.10);
    }

    var envScore = cape >= 1500 ? 85.0 : (cape >= 900 ? 60.0 : (cape >= 400 ? 35.0 : 15.0));
    if (relativeHumidityPct != null) {
      if (relativeHumidityPct < 45 && cape < 300 && eta.status == 'clear') envScore -= 12.0;
      if (relativeHumidityPct >= 82) envScore += 8.0;
    }
    if (visual != null && !visual.isNight) {
      if (visual.darkCloudPct >= 45 && !visual.label.startsWith('Sol visible')) envScore += 12.0;
      if (visual.label.startsWith('Sol visible') || visual.label.startsWith('Cielo mayormente despejado')) envScore -= 15.0;
    }
    addFactor(envScore, 0.10);

    final pct = eta.status == 'raining_now' ? 100 : (wSum / wTotal).round().clamp(5, 99);
    final level = pct >= 80 ? 'MUY ALTA' : (pct >= 60 ? 'ALTA' : (pct >= 35 ? 'MODERADA' : 'BAJA'));
    final cloudSystem = _classifyClouds(cape, cloudLow, cloudMid, cloudHigh, maxRain15m, eta.status == 'raining_now');
    final windSummary = _formatWind(w700S, w700D, w850S, w850D, eta.status, maxRain15m);
    return RainForecastAnalysis(probabilityPct: pct, probabilityLevel: level, windSummary: windSummary, cloudSystem: cloudSystem, headline: 'Probabilidad de lluvia: $pct% ($level) · $cloudSystem');
  }

  /// Devuelve el periodo WRF oficial según la hora actual en Colombia (UTC-5).
  static ({String key, String label}) currentColombiaWrfPeriod() {
    final h = DateTime.now().toUtc().subtract(const Duration(hours: 5)).hour;
    if (h < 6) return (key: 'madrugada', label: 'madrugada');
    if (h < 12) return (key: 'manana', label: 'mañana');
    if (h < 18) return (key: 'tarde', label: 'tarde');
    return (key: 'noche', label: 'noche');
  }

  static String _classifyClouds(double cape, double low, double mid, double high, double rain15m, bool raining) {
    if (cape >= 1400 && (high >= 60 || rain15m >= 0.3 || raining)) {
      return 'Nubes de tormenta muy cargadas (alto potencial de aguacero)';
    }
    if (low >= 55 && mid >= 45) {
      return 'Nubes grises densas de lluvia continua (bajas ${low.round()}% · medias ${mid.round()}%)';
    }
    if (high >= 70 && cape >= 800) {
      return 'Nubes altas de tormenta cercana (${high.round()}% · posibles chubascos)';
    }
    if (low >= 55) return 'Nubes bajas grises (${low.round()}% · posible llovizna ligera)';
    if (mid >= 50) return 'Nubosidad media dispersa (${mid.round()}% · lluvia débil aislada)';
    return 'Nubes ligeras dispersas sin señal de tormenta';
  }

  static String _formatWind(double? s7, double? d7, double? s8, double? d8, String status, double maxRain) {
    final parts = <String>[];
    if (s7 != null && d7 != null) {
      parts.add('Las nubes se mueven desde ${_card(d7)} hacia ${_card((d7 + 180) % 360)} a ${s7.round()} km/h');
    }
    if (s8 != null && d8 != null) {
      parts.add('viento en superficie: ${s8.round()} km/h desde ${_card(d8)}');
    }
    if (parts.isEmpty) return 'Viento sin lectura de altura disponible';
    if (status == 'approaching') parts.add('empujando lluvia hacia tu sector');
    if (status == 'clear' && maxRain >= 0.5) parts.add('la lluvia activa del valle pasa fuera de tu zona');
    return parts.join(' · ');
  }

  static double? _peak(dynamic list, int take) {
    if (list is! List || list.isEmpty) return null;
    double? best;
    for (final v in list.take(take)) {
      if (v is num) best = best == null ? v.toDouble() : math.max(best, v.toDouble());
    }
    return best;
  }

  static double? _first(dynamic list) => (list is List && list.isNotEmpty && list.first is num) ? (list.first as num).toDouble() : null;
  static String _card(double deg) => const ['Norte', 'Noreste', 'Oriente', 'Sureste', 'Sur', 'Suroeste', 'Occidente', 'Noroeste'][(deg / 45).round() % 8];
}
