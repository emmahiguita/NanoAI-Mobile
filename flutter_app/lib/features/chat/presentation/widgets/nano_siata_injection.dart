// nano_siata_injection.dart — Shell HTML5/CSS limpio y minimalista estilo SIATA.
// QUÉ HACE: Renderiza un mapa vectorial limpio sin vegetación con solo 3 modos (Lluvia, Nubes,
//           Viento), barra temporal compacta y HUD con coordenadas visibles en primer plano.
// CÓMO FUNCIONA: Carga MapLibre GL JS v5.24.0, delega el motor a `NanoSiataMapScript` y
//                redimensiona el lienzo GL al montar o ajustar el WebView (`inject`).
// POR QUÉ EXISTE: Prioriza claridad cartográfica, coordenadas y nubes limpias (< 200 líneas).
library;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/performance/nano_device_performance_tier.dart';

import 'nano_siata_css.dart';
import 'nano_siata_map_script.dart';

/// Constructor e inyector del visor meteorológico minimalista estilo SIATA.
class NanoSiataInjection {
  const NanoSiataInjection._();

  static String _escapeHtml(String raw) => raw
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  static String _escapeJs(String raw) => raw
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', ' ')
      .replaceAll('\r', ' ');

  /// Construye el HTML único estilo SIATA con mapa vectorial limpio y coordenadas visibles.
  static String buildRealWeatherMapHtml({
    required double lat,
    required double lon,
    required bool isDark,
    bool hasLocationFix = true,
    double? accuracyMeters,
    String areaLabel = 'Ubicación actual',
    String? initialQuery,
    bool weatherMode = true,
  }) {
    final safeArea = _escapeHtml(areaLabel);
    final safeQuery = initialQuery == null ? '' : _escapeJs(initialQuery.trim());
    final int? acc = (accuracyMeters != null && accuracyMeters.isFinite && accuracyMeters > 0)
        ? accuracyMeters.clamp(1, 5000).round()
        : null;
    final css = NanoSiataCss.build(isDark: isDark);
    final latDir = lat >= 0 ? 'N' : 'S';
    final lonDir = lon >= 0 ? 'E' : 'O';
    final coordsText = '${lat.abs().toStringAsFixed(4)}° $latDir, ${lon.abs().toStringAsFixed(4)}° $lonDir';
    final coordsInitial = hasLocationFix
        ? '$coordsText${acc != null ? ' · ±$acc m' : ''}'
        : 'Toca el mapa para ver coordenadas';
    final script = NanoSiataMapScript.build(
      lat: lat,
      lon: lon,
      acc: acc,
      hasLocationFix: hasLocationFix,
      safeQuery: safeQuery,
      isDark: isDark,
      weatherMode: weatherMode,
      lowRam: NanoDevicePerformanceTier.instance.isLowRam,
    );
    final wxCls = weatherMode ? ' active' : '';

    return '''
<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"/>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no"/>
<link rel="preconnect" href="https://cdn.jsdelivr.net" crossorigin/>
<link rel="preconnect" href="https://mt0.google.com" crossorigin/>
<link rel="preconnect" href="https://mt1.google.com" crossorigin/>
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/maplibre-gl@5.24.0/dist/maplibre-gl.css"/>
<script src="https://cdn.jsdelivr.net/npm/maplibre-gl@5.24.0/dist/maplibre-gl.js"></script>
<style>$css</style></head><body>
<div id="map"></div><canvas id="wind-canvas"></canvas>
<div id="layer-bar">
  <button class="lyr-pill wx-pill$wxCls" data-layer="radar">Lluvia</button>
  <button class="lyr-pill wx-pill" data-layer="nubes">Nubes</button>
  <button class="lyr-pill" data-layer="viento">Viento</button>
  <button class="lyr-pill active" data-layer="camaras">Cáms</button>
  <button id="legend-btn" class="lyr-pill" type="button">Colores</button>
</div>
<div id="radar-bar" class="mini">
  <div class="rb-row">
    <button id="radar-prev" aria-label="Anterior">◀</button>
    <button id="radar-play" aria-label="Pausar">||</button>
    <button id="radar-next" aria-label="Siguiente">▶</button>
    <span id="radar-badge" class="badge-live">EN VIVO</span>
    <span id="radar-time">Cargando…</span>
    <button id="radar-min" type="button" aria-label="Expandir barra">▸</button>
  </div>
  <div class="rb-row rb-scrub">
    <button id="radar-current" type="button">Última toma</button>
    <input id="radar-scrub" type="range" min="0" max="0" value="0"/>
  </div>
</div>
<div id="legend-card" role="dialog">
  <div class="leg-head"><span>Colores de nubes, lluvia y cáms</span><button id="legend-close" type="button">✕</button></div>
  <div class="leg-sec">Nubes · GeoColor de NOAA o infrarrojo</div>
  <div class="leg-row"><i class="dot" style="background:#FFFFFF;border:1px solid #94A3B8"></i><span><b>Blanco brillante:</b> Nube densa / tope frío alto (tormenta o lluvia probable)</span></div>
  <div class="leg-row"><i class="dot" style="background:#CBD5E1"></i><span><b>Gris suave / translúcido:</b> Nube baja/media o cirros altos ligeros</span></div>
  <div class="leg-row"><i class="dot" style="background:#38BDF8"></i><span>En el Valle de Aburrá, Lluvia muestra los barridos de SIATA. Última toma vuelve al barrido más reciente recibido.</span></div>
  <div class="leg-sec">Precipitación · escala según el proveedor</div>
  <div class="leg-row"><i class="dot" style="background:#38BDF8"></i><span><b>Azul / Cian:</b> Eco de precipitación débil</span></div>
  <div class="leg-row"><i class="dot" style="background:#22C55E"></i><span><b>Verde:</b> Eco de precipitación</span></div>
  <div class="leg-row"><i class="dot" style="background:#EAB308"></i><span><b>Amarillo–Naranja:</b> Eco más intenso</span></div>
  <div class="leg-row"><i class="dot" style="background:#EF4444"></i><span><b>Rojo / Magenta:</b> Eco de alta intensidad</span></div>
  <div class="leg-sec">Cámaras en mapa</div>
  <div class="leg-row"><i class="dot" style="background:#38BDF8"></i><span><b>CAM</b> Cielo · <b style="color:#10B981">NIV</b> Quebrada · <b style="color:#F59E0B">VÍA</b> Vial · <b style="color:#A855F7">VID</b> Vídeo</span></div>
</div>
<div id="cam-card" role="dialog">
  <div class="leg-head"><span id="cam-title">Cámara</span><div class="cam-acts"><button id="cam-fly" type="button" aria-label="Ver en mapa">⌖</button><button id="cam-full" type="button" aria-label="Ampliar foto">⤢</button><button id="cam-min" type="button" aria-label="Ocultar cámara">―</button><button id="cam-close" type="button" aria-label="Cerrar">✕</button></div></div>
  <select id="cam-picker" aria-label="Elegir cámara" style="width:100%;margin:3px 0" hidden></select>
  <div id="cam-loc"></div>
  <div id="cam-media-wrap">
    <div id="cam-zoom-stage"><img id="cam-img" alt="Imagen de cámara"/></div>
    <div class="cam-zoom-pill"><button id="cam-zout" type="button" aria-label="Alejar foto">−</button><button id="cam-zreset" type="button" aria-label="Restablecer zoom">1×</button><button id="cam-zin" type="button" aria-label="Acercar foto">+</button></div>
  </div>
  <video id="cam-vid" controls autoplay muted playsinline style="display:none"></video>
  <iframe id="cam-yt" referrerpolicy="strict-origin-when-cross-origin" allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen></iframe>
  <div id="cam-meta"></div>
  <div id="cam-ctrls"><button id="cam-tl" type="button">▶ Timelapse</button><button id="cam-ref" type="button">↻ Actualizar</button></div>
</div>
<div id="vid-hub" role="dialog">
  <div class="leg-head"><span>Fotos y vídeos de cámaras</span><button id="vid-close" type="button">✕</button></div>
  <div id="srv-status"></div>
  <div class="vid-note">Elige una fuente pública o añade la dirección de tu cámara.</div>
  <div id="vid-presets"></div>
  <div class="vid-form"><input id="vid-name-in" class="vid-in" placeholder="Nombre"/><input id="vid-url-in" class="vid-in" placeholder="https://… (.m3u8/YT)"/><button id="vid-add-btn" type="button">+Ver</button></div>
  <div id="vid-custom"></div>
</div>
<div id="hud" class="collapsed">
  <div class="hud-top"><div id="hud-title">$safeArea</div><span id="hud-sev">ANALIZANDO</span><button id="hud-toggle" type="button" aria-label="Expandir panel">▴</button><button id="hud-hide" type="button" aria-label="Ocultar panel">―</button></div>
  <div class="hud-row2"><div id="hud-mini">Cargando clima en tiempo real…</div><div class="hud-acts"><button id="vid-btn" type="button">Fuentes</button><button id="cam-btn" type="button">Cámara</button></div></div>
  <div id="hud-body">
    <div id="hud-coords">$coordsInitial</div>
    <div id="hud-eta"></div>
    <div id="hud-metrics">Cargando clima en tiempo real…</div>
    <div class="hud-grid">
      <div class="hud-cell" id="hud-c1"><b>Lluvia:</b> --</div>
      <div class="hud-cell" id="hud-c2"><b>Viento:</b> --</div>
      <div class="hud-cell" id="hud-c3"><b>Alerta:</b> --</div>
      <div class="hud-cell" id="hud-c4"><b>Aire/Hum:</b> --</div>
    </div>
    <div id="hud-sub">SIATA en vivo + Open-Meteo</div>
  </div>
</div>
<script>$script</script></body></html>
''';
  }

  /// Ajusta el tamaño del lienzo MapLibre tras montar o redimensionar el WebView.
  static void inject(InAppWebViewController? controller) {
    controller?.evaluateJavascript(
      source: 'if (window.map && window.map.resize) { window.map.resize(); }',
    );
  }
}
