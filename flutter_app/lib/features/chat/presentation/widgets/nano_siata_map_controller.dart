// nano_siata_map_controller.dart — Controlador OOP y capas del mapa interactivo en vivo.
// QUÉ HACE: Gestiona zoom, búsqueda de lugares, GPS real, cambio de capas y apertura externa.
// POR QUÉ: Separa el controlador JS/nativo de los widgets HUD para mantener archivos < 150 líneas.
library;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/nano_map_target.dart';

/// Capas seleccionables del mapa interactivo en vivo.
enum SiataLayer {
  radar('Radar lluvia', '', 'radar'),
  lightning('Tormentas', '', 'rayos'),
  streams('Nubes satélite', '', 'nivel'),
  air('Calidad aire', '', 'calidad_aire');

  const SiataLayer(this.label, this.icon, this.id);
  final String label;
  final String icon;
  final String id;
}

/// Controlador reutilizable para operar el mapa Leaflet y navegación externa.
class NanoSiataMapController {
  InAppWebViewController? webController;
  NanoMapTarget? lastTarget;
  double? lastLat;
  double? lastLon;
  static const String portalUrl = 'https://api.open-meteo.com/';

  /// Acerca el nivel de zoom del mapa Leaflet.
  void zoomIn() => webController?.evaluateJavascript(
    source: 'if (window.map && window.map.zoomIn) { window.map.zoomIn(); }',
  );

  /// Aleja el nivel de zoom del mapa Leaflet.
  void zoomOut() => webController?.evaluateJavascript(
    source: 'if (window.map && window.map.zoomOut) { window.map.zoomOut(); }',
  );

  /// Busca un lugar por nombre mediante el geocodificador integrado en Leaflet.
  void searchPlace(String query) {
    final safe = query.trim().replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    if (safe.isEmpty) return;
    webController?.evaluateJavascript(
      source: "if (window.nanoSearchPlace) { window.nanoSearchPlace('$safe'); }",
    );
  }

  /// Obtiene la coordenada GPS actual del teléfono y centra el mapa con telemetría fresca.
  Future<bool> locateUser() async {
    final loc = await DeviceLocationService.instance.locateOnce();
    if (loc == null) return false;
    lastLat = loc.latitude;
    lastLon = loc.longitude;
    final ambient = await AmbientContextService.instance.getOrFetchForDevice();
    final rawLabel = ambient?.providerArea.isNotEmpty == true
        ? ambient!.providerArea
        : (ambient?.location ?? 'Ubicación actual');
    final safeLabel = rawLabel.replaceAll("'", r"\'");
    await webController?.evaluateJavascript(
      source:
          "if (window.nanoSetPosition) { window.nanoSetPosition(${loc.latitude}, ${loc.longitude}, ${loc.accuracyMeters.round()}, '$safeLabel'); }",
    );
    return true;
  }

  /// Conmuta la capa meteorológica activa en el visor HTML.
  void selectLayer(SiataLayer layer) {
    webController?.evaluateJavascript(
      source: "if (window.nanoSelectLayer) { window.nanoSelectLayer('${layer.id}'); }",
    );
  }

  /// Abre la ubicación actual o [target] en la app de mapas nativa del sistema.
  Future<bool> openInExternalMaps([NanoMapTarget? target]) async {
    final effective = target ??
        lastTarget ??
        NanoMapTarget(
          label: 'Ubicación actual',
          latitude: lastLat,
          longitude: lastLon,
        );
    final uri = effective.externalMapsUri(
      fallbackLat: lastLat,
      fallbackLon: lastLon,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Recarga la telemetría y capas del visor actual.
  void reload() => locateUser();
}
