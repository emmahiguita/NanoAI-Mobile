import 'browser_zoom_scripts.dart';
import 'browser_auth_scripts.dart';
import 'browser_pinch_zoom_engine.dart';
import 'browser_media_script.dart';

export 'browser_zoom_scripts.dart';
export 'browser_auth_scripts.dart';
export 'browser_pinch_zoom_engine.dart';

/// QUÉ HACE:
/// Fachada central de scripts JavaScript inyectados en InAppWebView (Media, Dark Mode, PiP).
///
/// CÓMO FUNCIONA:
/// Delega scripts de zoom a BrowserZoomScripts y scripts de auth a BrowserAuthScripts,
/// manteniendo compatibilidad con todo el código existente.
///
/// POR QUÉ:
/// Aplica el principio de Responsabilidad Única (SOLID) y arquitectura limpia,
/// garantizando que ningún archivo supere las 150 líneas de código.
class BrowserScripts {
  /// Lee el medio HTML activo antes de transferirlo a la superficie PiP.
  static const String readMediaStateScript = """
  (function() {
    try {
      const media = Array.from(document.querySelectorAll('video, audio'));
      const active = media.find(function(item) {
        return !item.paused && !item.ended;
      }) || media[0];
      if (!active) return null;
      return JSON.stringify({
        currentTime: Number.isFinite(active.currentTime) ? active.currentTime : 0,
        duration: Number.isFinite(active.duration) ? active.duration : 0,
        wasPlaying: !active.paused && !active.ended
      });
    } catch(e) { return null; }
  })();
  """;

  /// Detiene la fuente cuando el usuario mueve la reproducción al PiP.
  static const String pauseMediaScript = """
  (function() {
    try {
      const media = Array.from(document.querySelectorAll('video, audio'));
      media.forEach(function(item) { if (!item.paused) item.pause(); });
      return media.length > 0;
    } catch(e) { return false; }
  })();
  """;

  /// Restaura tiempo y estado en el reproductor PiP visible.
  static String restoreVisibleMediaScript({
    required double positionSeconds,
    required bool shouldPlay,
  }) {
    final position = positionSeconds.isFinite
        ? positionSeconds.clamp(0, 86400).toStringAsFixed(3)
        : '0';
    return """
    (function() {
      let attempts = 0;
      const timer = setInterval(function() {
        attempts += 1;
        const media = document.querySelector('video, audio');
        if (!media) {
          if (attempts >= 20) clearInterval(timer);
          return;
        }
        clearInterval(timer);
        try {
          const target = $position;
          if (target > 0 && Number.isFinite(media.duration)) {
            media.currentTime = Math.min(target, Math.max(0, media.duration - 0.25));
          }
          if (${shouldPlay ? 'true' : 'false'}) {
            media.play().catch(function(){});
          } else {
            media.pause();
          }
          // Enfoca el reproductor arriba para que el vídeo llene la ventana PiP.
          window.scrollTo(0, 0);
          if (media.tagName === 'VIDEO') {
            media.scrollIntoView({ block: 'center', inline: 'center' });
          }
        } catch(e) {}
      }, 250);
      return true;
    })();
    """;
  }

  /// Alternar reproducción / pausa de cualquier video o audio activo en la página
  static const String toggleMediaPlayPauseScript = """
  (function() {
    const videos = Array.from(document.querySelectorAll('video, audio'));
    let foundPlaying = false;
    for (let v of videos) {
      if (!v.paused && !v.ended && v.readyState > 2) {
        v.pause();
        foundPlaying = true;
      }
    }
    if (!foundPlaying && videos.length > 0) {
      videos[0].play().catch(function(){});
      return true;
    }
    return !foundPlaying;
  })();
  """;

  /// Aplica o retira de forma idempotente el modo oscuro web según [enabled].
  /// Evita invertir sitios ya oscuros y usa fondo #ffffff (que invertido al 90% da #1a1a1a).
  static String setDarkModeWebScript(bool enabled) => """
  (function() {
    let darkStyle = document.getElementById('__nano_dark_style');
    if (!${enabled ? 'true' : 'false'}) {
      if (darkStyle) darkStyle.remove();
      return false;
    }
    const isDark = (el) => {
      if (!el) return false;
      const m = getComputedStyle(el).backgroundColor.match(/rgba?\\((\\d+),\\s*(\\d+),\\s*(\\d+)(?:,\\s*([\\d.]+))?\\)/);
      return !!m && (m[4] === undefined || parseFloat(m[4]) > 0) && (0.299 * m[1] + 0.587 * m[2] + 0.114 * m[3]) < 110;
    };
    const alreadyDark = isDark(document.body) || isDark(document.documentElement);
    if (!darkStyle) {
      darkStyle = document.createElement('style');
      darkStyle.id = '__nano_dark_style';
      (document.head || document.documentElement).appendChild(darkStyle);
    }
    darkStyle.textContent = alreadyDark
      ? 'html, :root { color-scheme: dark !important; }'
      : 'html { color-scheme: dark !important; filter: invert(90%) hue-rotate(180deg) !important; background-color: #ffffff !important; } img, video, iframe, canvas, svg { filter: invert(100%) hue-rotate(180deg) !important; } iframe img, iframe video, svg svg, img svg { filter: none !important; }';
    return true;
  })();
  """;

  /// User Agent de escritorio alineado con el fallback Chromium de BrowserIdentityHelper.
  static const String desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36';

  // --- Delegaciones de Zoom y Viewport ---
  static String get pinchZoomEngineScript =>
      BrowserPinchZoomEngine.pinchZoomScript;
  static String setZoomLevelScript(double scale) =>
      BrowserZoomScripts.setZoomLevelScript(scale);
  static const String fitToScreenOverviewScript =
      BrowserZoomScripts.fitToScreenOverviewScript;
  static const String mobileViewportAdapterScript =
      BrowserZoomScripts.mobileViewportAdapterScript;
  static const String adaptiveDesktopViewportAdapterScript =
      BrowserZoomScripts.adaptiveDesktopViewportAdapterScript;
  static const String desktopViewportAdapterScript =
      BrowserZoomScripts.desktopViewportAdapterScript;

  /// Comparte el puente por eventos entre pestañas y PiP, sin sondeos permanentes.
  static const String audioServiceSyncScript = BrowserMediaScript.sync;

  /// Aísla el elemento `<video>` a pantalla completa en PiP y oculta feeds pesados.
  /// Reduce consumo GPU/CPU en la ventana flotante para evitar lags y cortes de audio.
  static const String pipIsolationScript = """
  (function() {
    var s = document.getElementById('__nano_pip_iso');
    if (!s) {
      s = document.createElement('style');
      s.id = '__nano_pip_iso';
      s.textContent = `
        html, body { background: #000 !important; overflow: hidden !important; margin: 0 !important;
          padding: 0 !important; width: 100vw !important; height: 100vh !important; }
        ytm-watch-next-results-renderer, ytm-comments-entry-point-header-renderer,
        ytm-pivot-bar-renderer, ytm-mobile-topbar-renderer, ytm-engagement-panel-section-list-renderer,
        ytm-playlist-panel-renderer, .watch-below-the-player, tp-yt-paper-dialog,
        #related, #comments, #secondary, #masthead-container { display: none !important; }
        video { position: fixed !important; top: 0 !important; left: 0 !important;
          width: 100vw !important; height: 100vh !important; max-width: none !important;
          max-height: none !important; object-fit: contain !important; background: #000 !important;
          z-index: 2147483647 !important; visibility: visible !important; opacity: 1 !important; }
      `;
      (document.head || document.documentElement).appendChild(s);
    }
    var vs = document.querySelectorAll('video');
    for (var i = 0; i < vs.length; i++) {
      var v = vs[i];
      v.style.setProperty('position', 'fixed', 'important');
      v.style.setProperty('inset', '0', 'important');
      v.style.setProperty('width', '100vw', 'important');
      v.style.setProperty('height', '100vh', 'important');
      v.style.setProperty('object-fit', 'contain', 'important');
      v.style.setProperty('z-index', '2147483647', 'important');
    }
  })();
  """;

  // --- Delegaciones de Autenticación y Credenciales ---
  static const String credentialManagerScript =
      BrowserAuthScripts.credentialManagerScript;
  static String buildAutofillScript(String username, String password) =>
      BrowserAuthScripts.buildAutofillScript(username, password);
}
