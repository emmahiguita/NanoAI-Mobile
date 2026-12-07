// nano_siata_map_controller.dart — Controlador del visor unificado MapLibre con puente SIATA.
// QUÉ HACE: Gestiona zoom, búsqueda por nombre o coordenadas, GPS real, recarga uniforme,
//           inyección de telemetría local SIATA (sin CORS) y apertura en Maps externo.
// CÓMO FUNCIONA: Centraliza llamadas JS seguras al WebView y limpia la referencia en `dispose`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';
import 'package:nanoai/core/services/weather/global_camera_network.dart';
import 'package:nanoai/core/services/weather/ideam_socrata_client.dart';
import 'package:nanoai/core/services/weather/siata_live_client.dart';
import 'package:nanoai/core/services/weather/siata_live_models.dart';
import 'package:nanoai/core/services/weather/siata_radar_bridge.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/nano_map_target.dart';

/// Controlador reutilizable para operar el mapa meteorológico unificado y navegación externa.
class NanoSiataMapController {
  InAppWebViewController? webController;
  NanoMapTarget? lastTarget;
  int _locationRequest = 0;
  String? _lastRadarFrameTime;
  double? lastLat;
  double? lastLon;
  static const String portalUrl = 'https://api.open-meteo.com/';

  /// Vincula el controlador WebView y expone el puente JS `nanoFetchSiata` sin CORS.
  void attachWebView(InAppWebViewController c, {required double fallbackLat, required double fallbackLon}) {
    webController = c;
    // Cada identificador abre un visor oficial concreto desde el catálogo.
    c.addJavaScriptHandler(
      handlerName: 'nanoOpenCameraProvider',
      callback: (args) async {
        final site = switch (args.firstOrNull) {
          'faa' => 'https://weathercams.faa.gov/',
          'windy' => 'https://www.windy.com/webcams',
          'yellowstone' => 'https://www.nps.gov/media/webcam/view.htm?id=CE843A37-74A2-4408-9176-26A8DCC97294',
          _ => null,
        };
        if (site == null) return false;
        try {
          return await launchUrl(Uri.parse(site), mode: LaunchMode.externalApplication);
        } on Exception {
          return false;
        }
      },
    );
    c.addJavaScriptHandler(
      handlerName: 'nanoFetchSiata',
      callback: (args) async {
        final qLat = args.isNotEmpty && args[0] is num ? (args[0] as num).toDouble() : fallbackLat;
        final qLon = args.length > 1 && args[1] is num ? (args[1] as num).toDouble() : fallbackLon;
        await refreshSiata(qLat, qLon);
      },
    );
    c.addJavaScriptHandler(handlerName: 'nanoFetchSiataRadar', callback: (_) async => refreshSiataRadar(lastLat, lastLon));
  }

  /// Libera timers JS, capas MapLibre y la referencia al WebView para evitar fugas de memoria.
  void dispose() {
    final c = webController;
    _locationRequest++;
    _lastRadarFrameTime = null;
    webController = null;
    if (c != null) {
      unawaited(c.evaluateJavascript(source: 'if (window.nanoDispose) { window.nanoDispose(); }').catchError((_) {}));
    }
  }

  /// Acerca el nivel de zoom del mapa MapLibre con transición suave.
  void zoomIn() => webController?.evaluateJavascript(source: 'if (window.map && window.map.zoomIn) { window.map.zoomIn({duration:240}); }');

  /// Aleja el nivel de zoom del mapa MapLibre con transición suave.
  void zoomOut() => webController?.evaluateJavascript(source: 'if (window.map && window.map.zoomOut) { window.map.zoomOut({duration:240}); }');

  /// Busca un lugar por nombre mediante el geocodificador integrado.
  void searchPlace(String query) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    final safe = jsonEncode(clean);
    webController?.evaluateJavascript(source: 'if (window.nanoSearchPlace) { window.nanoSearchPlace($safe); }');
  }

  /// Envía una instantánea compacta de sensores SIATA al motor MapLibre del WebView.
  Future<void> pushSiataSnapshot(Map<String, dynamic> payload) async {
    final c = webController;
    if (c == null) return;
    final encoded = jsonEncode(payload).replaceAll('<', r'\u003c');
    await c.evaluateJavascript(source: 'if (window.nanoApplySiataData) { window.nanoApplySiataData($encoded); }');
    if (lastLat != null && lastLon != null) {
      final cams = await GlobalCameraNetwork.discoverForMap(lastLat!, lastLon!);
      final camsEncoded = jsonEncode(cams).replaceAll('<', r'\u003c');
      await c.evaluateJavascript(source: 'if (window.nanoMergeCameras) { window.nanoMergeCameras($camsEncoded); }');
    }
  }

  /// Consulta SIATA/SIMM en Aburrá o redes globales de cámaras fuera del valle (sin CORS).
  Future<void> refreshSiata(double? lat, double? lon, {bool forceRefresh = false}) async {
    if (lat == null || lon == null) return;
    final request = ++_locationRequest;
    lastLat = lat;
    lastLon = lon;
    if (!SiataZoneCatalog.isInValleDeAburra(lat, lon)) {
      final res = await Future.wait<dynamic>([
        GlobalCameraNetwork.discoverForMap(lat, lon),
        if (IdeamSocrataClient.isInColombia(lat, lon)) IdeamSocrataClient.fetchNear(lat, lon) else Future<IdeamRegionSnapshot?>.value(null),
      ]);
      final globalCams = res[0] as List<Map<String, dynamic>>;
      final ideam = res[1] as IdeamRegionSnapshot?;
      final c = webController;
      if (c != null && request == _locationRequest) {
        final encoded = jsonEncode(globalCams).replaceAll('<', r'\u003c');
        await c.evaluateJavascript(source: 'if (window.nanoApplyGlobalCameras) { window.nanoApplyGlobalCameras($encoded); }');
        final feats = ideam?.windStationsGeoJson['features'] as List?;
        if (ideam != null && feats != null && feats.isNotEmpty) {
          final windJson = jsonEncode(ideam.windStationsGeoJson).replaceAll('<', r'\u003c');
          await c.evaluateJavascript(source: 'if (window.setWindData) { window.setWindData($windJson, windFallback ? windFallback.spd : null, windFallback ? windFallback.fromDeg : null); }');
        }
      }
      return;
    }
    final snapshot = await SiataLiveClient.fetchSnapshot(lat: lat, lon: lon, forceRefresh: forceRefresh);
    if (snapshot != null && webController != null && request == _locationRequest) {
      await pushSiataSnapshot(snapshot.toWebPayload());
    }
  }

  /// Inyecta solo una imagen SIATA nueva cuando cambia su hash, evitando transferir
  /// repetidamente la misma textura WebP y manteniendo el mapa sincronizado.
  Future<void> refreshSiataRadar(double? lat, double? lon) async {
    final c = webController;
    final update = await SiataRadarBridge.fetch(lat, lon, _lastRadarFrameTime);
    if (update == null || c == null) return;
    _lastRadarFrameTime = update.time;
    await c.evaluateJavascript(source: update.script);
  }

  /// Obtiene la coordenada GPS actual del teléfono y centra el mapa con telemetría fresca.
  Future<bool> locateUser() async {
    final loc = await DeviceLocationService.instance.locateOnce();
    if (loc == null) return false;
    lastLat = loc.latitude;
    lastLon = loc.longitude;
    final ambient = Platform.isWindows ? null : await AmbientContextService.instance.getOrFetchForDevice();
    final rawLabel = ambient?.providerArea.isNotEmpty == true ? ambient!.providerArea : (ambient?.location ?? (Platform.isWindows ? 'Ubicación de Windows' : 'Ubicación actual'));
    final safeLabel = jsonEncode(rawLabel);
    await webController?.evaluateJavascript(source: 'if (window.nanoSetPosition) { window.nanoSetPosition(${loc.latitude}, ${loc.longitude}, ${loc.accuracyMeters.round()}, $safeLabel); }');
    await refreshSiata(loc.latitude, loc.longitude);
    return true;
  }

  /// Abre la ubicación actual o [target] en la app de mapas nativa del sistema.
  Future<bool> openInExternalMaps([NanoMapTarget? target]) async {
    final effective = target ?? lastTarget ?? NanoMapTarget(label: 'Ubicación actual', latitude: lastLat, longitude: lastLon);
    final uri = effective.externalMapsUri(fallbackLat: lastLat, fallbackLon: lastLon);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Renueva las capas meteorológicas y sensores SIATA de manera uniforme en todas las plataformas.
  void reload() {
    webController?.evaluateJavascript(source: 'if (window.nanoRefresh) { window.nanoRefresh(); } else { window.location.reload(); }');
    refreshSiata(lastLat, lastLon, forceRefresh: true);
  }
}
