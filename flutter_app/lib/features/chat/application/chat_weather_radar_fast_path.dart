import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/models/chat_models.dart';
import '../../../core/services/ambient_context_service.dart';
import '../../../core/services/device_location_service.dart';
import '../../../core/services/open_meteo_weather_client.dart';
import '../../../core/services/weather/global_camera_network.dart';
import '../../../core/services/weather/global_nowcast_client.dart';
import '../../../core/services/weather/ideam_socrata_client.dart';
import '../../../core/services/weather/multi_db_rain_consensus.dart';
import '../../../core/services/weather/rain_eta_models.dart';
import '../../../core/services/weather/rain_probability_engine.dart';
import '../../../core/services/weather/siata_live_client.dart';
import '../../../core/services/weather/siata_live_models.dart';
import '../../../core/services/weather/siata_sector_resolver.dart';
import '../domain/chat_turn_route_result.dart';

/// QUÉ HACE:
/// Resuelve consultas de lluvia, probabilidad %, dirección del viento, nubes de lluvia, cámaras
/// de cielo y cámaras de quebrada/nivel sin LLM, combinando GPS real, SIATA, consenso multi-base
/// (ECMWF/GFS/ICON/MET Norway) y análisis visual RGB + cambio temporal.
///
/// CÓMO FUNCIONA:
/// Resuelve el sector solicitado por nombre o usa GPS; prioriza cámara de cielo o quebrada según
/// intención y entrega tarjeta interactiva con foto instantánea y mapa Google Maps HD.
///
/// POR QUÉ EXISTE:
/// Diagnóstico meteorológico completo y verificable al instante sin depender de LLM (< 195 líneas).
class ChatWeatherRadarFastPath {
  const ChatWeatherRadarFastPath();

  static final RegExp _radarIntentRegex = RegExp(
    r'(?:radar\s+meteorol[oó]gico|radar\s+de\s+lluvia|mapa\s+meteorol[oó]gico|'
    r'mapa\s+del\s+clima|radar\s+siata|clima\s+y\s+radar|radar\s+y\s+clima|'
    r'va\s+a\s+llover|va\s+llover|est[aá]\s+lloviendo|esta\s+lloviendo|'
    r'probabilidad\s+de\s+lluvia|direcci[oó]n\s+del\s+viento|nubes\s+de\s+lluvia|'
    r'(?:en\s+cu[aá]nto\s+tiempo|cu[aá]ndo|por\s+qu[eé]\s+sector|por\s+d[oó]nde|hacia\s+d[oó]nde|de\s+d[oó]nde|en\s+qu[eé]\s+direcci[oó]n|cu[aá]nto\s+dura).*?(?:llover|llueve|llega|sopla|viento|entra|inicia)|'
    r'(?:c[aá]maras?|im[aá]genes?|fotos?)\s+(?:del\s+cielo|siata|simm|quebrada|nivel|deprimido|m[aá]s\s+cercan[ao]|en\s+vivo|en\s+\w+|de\s+\w+)|'
    r'(?:c[oó]mo\s+est[aá]\s+el\s+|ver\s+|mu[eé]strame\s+)(?:tr[aá]fico|v[ií]a|simm)\b|'
    r'c[oó]mo\s+est[aá]\s+el\s+(?:clima|tiempo|cielo|viento)|como\s+esta\s+el\s+(?:clima|tiempo|cielo|viento)|'
    r'(?:ver|abre|abrir|mu[eé]strame|mostrar|c[oó]mo\s+est[aá]|como\s+esta)\s+'
    r'(?:el\s+|la\s+)?(?:radar|mapa\s+del\s+clima|clima\s+actual|lluvia|quebrada))',
    caseSensitive: false,
  );

  static final RegExp _streamAskRegex = RegExp(r'\b(?:quebrada|nivel|deprimido|inundaci[oó]n)\b', caseSensitive: false);
  static final RegExp _explicitWebRegex = RegExp(r'(?:https?://|\b(?:navega|browser|p[aá]gina\s+web)\b)', caseSensitive: false);

  static bool matches(String text) {
    final clean = text.trim();
    if (clean.isEmpty || _explicitWebRegex.hasMatch(clean)) return false;
    return _radarIntentRegex.hasMatch(clean);
  }

  /// Obtiene GPS o sector solicitado + análisis probabilístico + viento dual + cámaras reales.
  Future<ChatTurnRouteResult?> tryRoute(String text) async {
    if (!matches(text)) return null;

    final requested = await SiataSectorResolver.resolveFromPrompt(text);
    final fix = requested == null ? await DeviceLocationService.instance.locateOnce().timeout(const Duration(seconds: 9), onTimeout: () => null) : null;
    final double? targetLat = requested?.lat ?? fix?.latitude;
    final double? targetLon = requested?.lon ?? fix?.longitude;

    final AmbientContext? ambient = targetLat != null && targetLon != null
        ? (requested != null || Platform.isWindows
              ? await OpenMeteoWeatherClient.fetch('$targetLat,$targetLon', requestedLabel: requested?.name ?? 'Ubicación de Windows', accuracyMeters: fix?.accuracyMeters)
              : await AmbientContextService.instance.getOrFetchForDevice().timeout(const Duration(seconds: 5), onTimeout: () => null))
        : null;

    final inAburra = targetLat != null && targetLon != null && SiataZoneCatalog.isInValleDeAburra(targetLat, targetLon);
    final siata = inAburra ? await SiataLiveClient.fetchSnapshot(lat: targetLat, lon: targetLon).timeout(const Duration(milliseconds: 5000), onTimeout: () => null) : null;

    MultiDbRainConsensus? globalConsensus = siata?.consensus;
    List<Map<String, dynamic>> globalCams = const [];
    IdeamRegionSnapshot? ideam;
    ({RainEtaResult eta, RainForecastAnalysis analysis})? globalNowcast;
    if (!inAburra && targetLat != null && targetLon != null) {
      final client = http.Client();
      try {
        final ext = await Future.wait<dynamic>([
          if (globalConsensus == null) MultiDbRainConsensusClient.fetch(client, lat: targetLat, lon: targetLon).timeout(const Duration(seconds: 4), onTimeout: () => null) else Future.value(globalConsensus),
          GlobalCameraNetwork.discoverNear(targetLat, targetLon, sharedClient: client).timeout(const Duration(seconds: 5), onTimeout: () => const <Map<String, dynamic>>[]),
          IdeamSocrataClient.fetchNear(targetLat, targetLon, sharedClient: client).timeout(const Duration(seconds: 5), onTimeout: () => null),
        ]);
        globalConsensus = ext[0] as MultiDbRainConsensus?;
        globalCams = ext[1] as List<Map<String, dynamic>>;
        ideam = ext[2] as IdeamRegionSnapshot?;
        globalNowcast = await GlobalNowcastClient.fetch(client, lat: targetLat, lon: targetLon, consensus: globalConsensus, ideam: ideam).timeout(const Duration(seconds: 4), onTimeout: () => null);
      } finally {
        client.close();
      }
    }

    final area = requested?.name ?? (ambient?.providerArea.isNotEmpty == true ? ambient!.providerArea : (ambient?.location.trim() ?? ''));
    final weather = ambient?.weather.trim() ?? '';
    final buffer = StringBuffer();
    if (requested != null) buffer.writeln('Sector consultado: ${requested.name}.');
    if (weather.isNotEmpty) {
      buffer.writeln('Clima actual${area.isNotEmpty ? ' en **$area**' : ''}: $weather.');
    } else if (area.isNotEmpty) {
      buffer.writeln('Radar meteorológico para **$area**.');
    } else {
      buffer.writeln('Radar meteorológico listo en el visor interactivo del Chat.');
    }

    final effAnalysis = siata?.analysis ?? globalNowcast?.analysis;
    final effEta = siata?.rainEta ?? globalNowcast?.eta;
    if (effAnalysis != null) {
      buffer.writeln('**Probabilidad de lluvia: ${effAnalysis.probabilityPct}% (${effAnalysis.probabilityLevel})**.');
      buffer.writeln('Nubes ahora: ${effAnalysis.cloudSystem}.');
      buffer.writeln('Dirección del viento: ${effAnalysis.windSummary}.');
    }
    if (effEta != null) {
      buffer.writeln('¿Cuándo llovería?: **${effEta.summary}**.');
      if (effEta.trajectorySummary != null) buffer.writeln('Por qué sector entra: ${effEta.trajectorySummary}.');
    }
    if (siata?.rainEta != null) {
      final eta = siata!.rainEta!;
      final LiveSkyCameraMatch? cam = (_streamAskRegex.hasMatch(text) && siata.nearestStreamCamera != null) ? siata.nearestStreamCamera : eta.liveCamera;
      if (cam != null) {
        final distTxt = cam.distanceKm != null ? ' · a ${cam.distanceKm!.toStringAsFixed(1)} km${cam.bearingCardinal != null ? ' al ${cam.bearingCardinal}' : ''}' : '';
        final barrioTxt = cam.barrio != null ? ' · Barrio/zona: ${cam.barrio}' : '';
        final coordsTxt = (cam.lat != null && cam.lon != null) ? ' (${cam.lat!.toStringAsFixed(4)}, ${cam.lon!.toStringAsFixed(4)})' : '';
        buffer.writeln('Cámara más cercana (${cam.name}$barrioTxt$coordsTxt$distTxt · ${cam.lensLabel}, hace ${cam.ageMinutes} min · consulta cada 60 s): ${cam.contextLabel} — [Ver foto actual](${cam.url}).');
        if (cam.visualAnalysis != null) buffer.writeln('Análisis visual de la foto: **${cam.visualAnalysis}**.');
      }
      if (!_streamAskRegex.hasMatch(text) && siata.nearestStreamCamera != null && ((siata.nearestStreamCamera!.distanceKm ?? 99) <= 2.5 || siata.streamAlertCount > 0)) {
        final st = siata.nearestStreamCamera!;
        buffer.writeln('Cámara de quebrada cercana (${st.name} · a ${st.distanceKm?.toStringAsFixed(1)} km al ${st.bearingCardinal}, hace ${st.ageMinutes} min) — [Ver nivel actual](${st.url}).');
      }
      if (siata.liveCameras.isNotEmpty) {
        buffer.writeln('Cámaras y puntos de control oficiales en el mapa: '
            '**${siata.liveCameras.length}** (SIATA + SIMM Medellín).');
      }
    } else if (globalCams.isNotEmpty) {
      final top = globalCams.first;
      final vid = top['videoUrl'] as String?;
      final linkUrl = vid ?? '${top['url']}';
      buffer.writeln('Cámara más cercana (${top['name']} · ${top['source']} · a ${top['distanceKm']} km al ${top['bearingCardinal']}) — [${vid != null ? 'Ver vídeo publicado' : 'Ver foto actual'}]($linkUrl).');
      buffer.writeln('Red regional cargada en el mapa: **${globalCams.length} cámaras** (${top['source']}).');
    }
    if (ideam != null && ideam.summary.isNotEmpty) buffer.writeln('Estación oficial ${ideam.summary}.');
    if (siata?.ideamSummary?.isNotEmpty == true) buffer.writeln('Verificación IDEAM: ${siata!.ideamSummary}.');
    if (globalConsensus != null) buffer.writeln('${globalConsensus.summary}.');
    if (siata?.wrf != null) {
      final w = siata!.wrf!;
      final per = RainProbabilityEngine.currentColombiaWrfPeriod();
      buffer.writeln('SIATA (${w.zoneName}): ${w.tempMin}–${w.tempMax} °C, lluvia ${per.label} ${w.rainPeriods[per.key] ?? '--'}.');
    }
    if (siata != null && (siata.streamAlertCount > 0 || siata.maxRain15m >= 0.5)) {
      buffer.writeln('Red local SIATA: máx. 15 min ${siata.maxRain15m.toStringAsFixed(1)} mm${siata.streamAlertCount > 0 ? ' · ${siata.streamAlertCount} quebrada(s) en alerta' : ''}.');
    }
    if (targetLat != null && targetLon != null) buffer.writeln('Coordenadas: ${targetLat.toStringAsFixed(5)}, ${targetLon.toStringAsFixed(5)}.');
    if (ambient?.observationTime.isNotEmpty == true) buffer.writeln('${(requested != null || Platform.isWindows) ? 'Modelo Open-Meteo' : 'Observación'}: ${ambient!.observationTime}.');
    buffer.write('Toca la tarjeta abajo para ver la cámara o consultar la hora de cada cuadro en el mapa.');

    return ChatTurnRouteResult.completed(
      ChatMessage(id: DateTime.now().microsecondsSinceEpoch.toString(), sender: MessageSender.ai, text: buffer.toString().trim(), timestamp: DateTime.now(), status: MessageStatus.sent, source: MessageSource.device, suggestions: const ['¿Va a llover hoy?', 'Cámara de Bello', 'Cámara de quebrada cercana']),
    );
  }
}
