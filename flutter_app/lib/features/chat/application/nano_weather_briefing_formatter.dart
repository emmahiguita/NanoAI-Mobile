// nano_weather_briefing_formatter.dart — Síntesis clara y profesional del parte meteorológico.
// QUÉ HACE:
// Convierte telemetría real (SIATA, IDEAM, consenso ECMWF/GFS/ICON, Open-Meteo y cámaras)
// en un resumen entendible de 4–5 líneas apto para lectura rápida y síntesis de voz (TTS).
//
// CÓMO FUNCIONA:
// Aplica presupuesto de prioridad (Pirate Weather / Breezy Weather / WeatherMaster):
//   Alerta real > Estado actual > Ventana de lluvia e intensidad WMO (mm/h) > Cámara > Fuentes.
// Conserva las anclas (`Clima actual en ...`, `Sector consultado:`) que parsea NanoRichWeatherCard.
//
// POR QUÉ EXISTE:
// Evita volcar muros de 16 líneas con coordenadas crudas, siglas internas y metadatos repetidos.
library;

import '../../../core/services/weather/ideam_socrata_client.dart';
import '../../../core/services/weather/multi_db_rain_consensus.dart';
import '../../../core/services/weather/rain_eta_models.dart';
import '../../../core/services/weather/rain_probability_engine.dart';
import '../../../core/services/weather/siata_live_models.dart';

/// Formateador determinista de boletines meteorológicos claros a partir de datos reales.
abstract final class NanoWeatherBriefingFormatter {
  static final RegExp _windOrCloudAsk = RegExp(
    r'\b(?:viento|brisa|racha|nubes?|cielo|tormenta)\b',
    caseSensitive: false,
  );

  /// Traduce acumulación de 15 min a tasa horaria WMO/Open-Meteo (`mm/h`) en español natural.
  static String? describeRainRate15m(double rain15m) {
    final mmPerHour = rain15m * 4.0;
    if (mmPerHour < 0.4) return null;
    if (mmPerHour < 2.5) return 'lluvia débil (${mmPerHour.toStringAsFixed(1)} mm/h)';
    if (mmPerHour < 7.6) return 'lluvia moderada (${mmPerHour.toStringAsFixed(1)} mm/h)';
    if (mmPerHour < 15.0) return 'lluvia fuerte (${mmPerHour.toStringAsFixed(1)} mm/h)';
    return 'aguacero intenso (${mmPerHour.toStringAsFixed(1)} mm/h)';
  }

  /// Construye un boletín meteorológico conciso, profesional y 100% respaldado por sensores reales.
  static String format({
    required String prompt,
    required bool askedForStream,
    required String? requestedSector,
    required String area,
    required String weather,
    required RainForecastAnalysis? analysis,
    required RainEtaResult? eta,
    required SiataSnapshot? siata,
    required List<Map<String, dynamic>> globalCams,
    required IdeamRegionSnapshot? ideam,
    required MultiDbRainConsensus? consensus,
  }) {
    final out = StringBuffer();
    if (requestedSector != null) out.writeln('Sector consultado: $requestedSector.');
    if (weather.isNotEmpty) {
      out.writeln('Clima actual${area.isNotEmpty ? ' en **$area**' : ''}: $weather.');
    } else if (area.isNotEmpty) {
      out.writeln('Radar meteorológico para **$area**.');
    } else {
      out.writeln('Radar meteorológico listo en el visor interactivo.');
    }

    // Prioridad 1: Alertas reales de quebrada o lluvia intensa medida en red local.
    final streamAlerts = siata?.streamAlertCount ?? 0;
    final rateLabel = siata != null ? describeRainRate15m(siata.maxRain15m) : null;
    if (streamAlerts > 0) {
      final ratePart = rateLabel != null ? ' con $rateLabel en la zona' : '';
      out.writeln('**Alerta**: $streamAlerts quebrada(s) en nivel de alerta$ratePart.');
    } else if (rateLabel != null && (siata?.maxRain15m ?? 0) >= 1.5) {
      out.writeln('**Intensidad medida**: $rateLabel en estaciones cercanas.');
    }

    // Prioridad 2: Probabilidad real + ventana nowcast (regla anti-ruido >= 25% PoP).
    if (analysis != null || eta != null) {
      final parts = <String>[];
      if (analysis != null) {
        final lvl = analysis.probabilityLevel.toLowerCase();
        parts.add('${analysis.probabilityPct}% ($lvl)');
      }
      if (eta != null && eta.summary.trim().isNotEmpty) {
        parts.add(eta.summary.trim());
      }
      if (parts.isNotEmpty) out.writeln('**Lluvia**: ${parts.join(' · ')}.');
      if (eta?.trajectorySummary != null && (analysis?.probabilityPct ?? 100) >= 25) {
        out.writeln('**Trayectoria**: ${eta!.trajectorySummary}.');
      }
    }

    // Prioridad 3: Viento y nubosidad solo si el usuario los pidió o hay actividad relevante.
    final wantWindClouds = _windOrCloudAsk.hasMatch(prompt) || (analysis?.probabilityPct ?? 0) >= 40;
    if (analysis != null && wantWindClouds) {
      out.writeln('**Cielo y viento**: ${_humanizeCloud(analysis.cloudSystem)}. ${_humanizeWind(analysis.windSummary)}.');
    }

    // Prioridad 4: Cámara más cercana en formato limpio (sin coordenadas crudas ni polling).
    _appendCameraLine(out, siata: siata, globalCams: globalCams, askedForStream: askedForStream);

    // Prioridad 5: Cierre sobrio con fuentes reales en una sola línea.
    final sources = <String>[
      if (siata != null) 'radar y red SIATA',
      if (ideam != null || (siata?.ideamSummary?.isNotEmpty == true)) 'IDEAM',
      if (consensus != null) 'modelos globales (ECMWF/GFS/ICON)',
      if (siata == null && consensus == null) 'Open-Meteo',
    ];
    final camCount = siata?.liveCameras.length ?? globalCams.length;
    final camHint = camCount > 0 ? ' · $camCount cámaras en el mapa' : '';
    out.write('*Fuentes reales: ${sources.join(', ')}$camHint. Toca la tarjeta abajo para ver el radar en vivo.*');
    return out.toString().trim();
  }

  static void _appendCameraLine(
    StringBuffer out, {
    required SiataSnapshot? siata,
    required List<Map<String, dynamic>> globalCams,
    required bool askedForStream,
  }) {
    if (siata?.rainEta != null) {
      final cam = (askedForStream && siata!.nearestStreamCamera != null)
          ? siata.nearestStreamCamera
          : siata!.rainEta!.liveCamera;
      if (cam != null) {
        final dist = cam.distanceKm != null
            ? 'a ${cam.distanceKm!.toStringAsFixed(1)} km${cam.bearingCardinal != null ? ' al ${cam.bearingCardinal}' : ''}'
            : '';
        final meta = [if (dist.isNotEmpty) dist, 'hace ${cam.ageMinutes} min'].join(', ');
        final vis = cam.visualAnalysis != null ? ' (${cam.visualAnalysis})' : '';
        out.writeln('**Cámara cercana**: ${cam.name} ($meta)$vis — [Ver foto actual](${cam.url}).');
      }
      if (!askedForStream &&
          siata.nearestStreamCamera != null &&
          (siata.streamAlertCount > 0 || (siata.nearestStreamCamera!.distanceKm ?? 99) <= 2.0)) {
        final st = siata.nearestStreamCamera!;
        out.writeln('**Quebrada cercana**: ${st.name} (a ${st.distanceKm?.toStringAsFixed(1)} km al ${st.bearingCardinal}) — [Ver nivel](${st.url}).');
      }
      return;
    }
    if (globalCams.isNotEmpty) {
      final top = globalCams.first;
      final vid = top['videoUrl'] as String?;
      final link = vid ?? '${top['url']}';
      final lbl = vid != null ? 'Ver vídeo' : 'Ver foto actual';
      out.writeln('**Cámara cercana**: ${top['name']} (a ${top['distanceKm']} km al ${top['bearingCardinal']}) — [$lbl]($link).');
    }
  }

  static String _humanizeCloud(String raw) => raw.replaceAll(RegExp(r'\s*\([^)]*CAPE[^)]*\)', caseSensitive: false), '').trim();

  static String _humanizeWind(String raw) => raw
      .replaceAll('700 hPa', 'en altura')
      .replaceAll('850 hPa', 'en superficie')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
