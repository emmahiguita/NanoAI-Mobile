// whatsapp_web_desktop_scripts.dart — Adaptador 100% nativo para WhatsApp Web en Escritorio (< 120 líneas).
// QUÉ HACE: Permite que WhatsApp Web use su layout multicolumna nativo de escritorio sin
//   inyectar el rail móvil de 52px, limpiando desbordes horizontales y banners promocionales.
// CÓMO FUNCIONA: Aplica reglas CSS fluidas (`width: 100%`, `min-width: 0`) e instala un
//   limpiador DOM con debounce que oculta únicamente el banner "Obtener WhatsApp para Windows/Mac".
// POR QUÉ EXISTE: Evita líneas verticales sobre avatares y conserva la vista 2-columnas nativa.
library;

class WhatsAppWebDesktopScripts {
  const WhatsAppWebDesktopScripts._();

  /// Script JS reutilizable para ocultar únicamente banners promocionales de descarga de escritorio.
  static const String hideUpsellHelperJs = r'''
window.__nanoWaHideUpsells = function() {
  try {
    var side = document.getElementById('side');
    if (!side) return;
    var rx = /obtener whatsapp para|get whatsapp for (windows|mac)|descargar whatsapp/i;
    side.querySelectorAll('a[href*="whatsapp.com/download"], button, [role="button"]').forEach(function(el) {
      if (el.closest('[role="listitem"], [role="row"], #pane-side')) return;
      var txt = (el.innerText || el.getAttribute('aria-label') || '').trim();
      var isDl = el.matches('a[href*="whatsapp.com/download"]') || rx.test(txt) ||
        !!el.querySelector('[data-icon="windows"], [data-icon="laptop-windows"], [data-icon="wa-desktop-upsell"], [data-icon="apple-logo"]');
      if (!isDl) return;
      var box = el.closest('[data-testid="download-windows-banner"]') || el.parentElement;
      if (box && box !== side && !box.contains(document.getElementById('pane-side'))) {
        box.style.setProperty('display', 'none', 'important');
      } else {
        el.style.setProperty('display', 'none', 'important');
      }
    });
  } catch (_) {}
};''';

  /// CSS mínimo y no invasivo para escritorio nativo (sin rail falso ni ocultar `#main`).
  /// Incluye reglas fluidas para paneles estrechos: nada de anchos fijos que
  /// superpongan la lista sobre la conversación ni chips que desborden.
  static const String nativeDesktopCss = r'''
html.nano-wa-desktop-native,
html.nano-wa-desktop-native body,
html.nano-wa-desktop-native #app,
html.nano-wa-desktop-native .app-wrapper-web {
  width: 100% !important; max-width: 100% !important;
  height: 100% !important; min-width: 0 !important; min-height: 0 !important;
  margin: 0 !important; padding: 0 !important;
  overflow: hidden !important; box-sizing: border-box !important;
}
html.nano-wa-desktop-native .app-wrapper-web {
  display: flex !important; align-items: stretch !important; justify-content: flex-start !important;
}
html.nano-wa-desktop-native body { overflow-x: hidden !important; }
html.nano-wa-desktop-native .app-wrapper-web > div,
html.nano-wa-desktop-native .two {
  width: 100% !important; max-width: 100% !important;
  min-width: 0 !important; min-height: 0 !important; height: 100% !important;
  top: 0 !important; margin: 0 !important; box-shadow: none !important;
}
/* Columnas flexibles: solo cuando ya existe la lista de chats. En la pantalla
   de login de WhatsApp no hay #pane-side y estas reglas recortaban el panel. */
html.nano-wa-desktop-native.nano-wa-chat #side {
  flex: 0 0 auto !important;
  min-width: 0 !important;
  max-width: 42% !important;
}
html.nano-wa-desktop-native.nano-wa-chat #main {
  flex: 1 1 auto !important;
  min-width: 0 !important;
  overflow: hidden !important;
}
html.nano-wa-desktop-native.nano-wa-chat #main > div,
html.nano-wa-desktop-native.nano-wa-chat #main header { min-width: 0 !important; }
/* Pestañas/chips de filtro (Todos, No leídos, Favoritos): encogen con elipsis. */
html.nano-wa-desktop-native.nano-wa-chat #side [role="tablist"] {
  min-width: 0 !important;
  overflow-x: auto !important;
  scrollbar-width: none !important;
}
html.nano-wa-desktop-native.nano-wa-chat #side [role="tablist"]::-webkit-scrollbar {
  display: none !important;
}
html.nano-wa-desktop-native.nano-wa-chat #side [role="tablist"] [role="tab"] {
  min-width: 0 !important;
  flex: 1 1 auto !important;
  overflow: hidden !important;
  text-overflow: ellipsis !important;
  white-space: nowrap !important;
}
/* El compositor y los medios nunca invaden la cabecera ni el borde derecho. */
html.nano-wa-desktop-native.nano-wa-chat #main footer {
  position: relative !important;
  z-index: 2 !important;
}
html.nano-wa-desktop-native.nano-wa-chat #main img,
html.nano-wa-desktop-native.nano-wa-chat #main video {
  max-width: 100% !important;
  height: auto !important;
}
/* Ventana angosta: lista y conversación se reparten sin solaparse. */
html.nano-wa-desktop-native.nano-wa-chat.nano-wa-compact #side {
  max-width: 52% !important;
}
html.nano-wa-desktop-native.nano-wa-chat.nano-wa-compact #side header,
html.nano-wa-desktop-native.nano-wa-chat.nano-wa-compact #main header {
  padding-inline: 6px !important;
}
html.nano-wa-desktop-native [data-testid="download-windows-banner"],
html.nano-wa-desktop-native div:has(> a[href*="whatsapp.com/download"]),
html.nano-wa-desktop-native #side > div:has([data-icon="windows"]),
html.nano-wa-desktop-native #side > div:has([data-icon="laptop-windows"]),
html.nano-wa-desktop-native #side > div:has([data-icon="wa-desktop-upsell"]),
html.nano-wa-desktop-native #side > div:has([data-icon="apple-logo"]) {
  display: none !important;
}
''';

  /// Ajusta el layout al ancho real del host: activa el modo compacto y avisa
  /// al CSS para que ninguna columna fija provoque solapamientos.
  static const String hostFitHelperJs = r'''
window.__nanoWaFitHost = function() {
  try {
    var html = document.documentElement;
    var w = html.clientWidth || window.innerWidth || 0;
    html.classList.toggle('nano-wa-compact', w > 0 && w < 760);
    // Solo el chat real (lista + conversación) habilita las reglas de columnas.
    // En login puede existir un `#pane-side` oculto en caché; `#main` no.
    html.classList.toggle(
      'nano-wa-chat',
      !!document.getElementById('pane-side') && !!document.getElementById('main')
    );
    html.style.setProperty('--nano-wa-host-width', w + 'px');
  } catch (_) {}
};''';


  /// Limpia overrides móviles/rail y activa el modo 100% nativo de escritorio.
  static String buildNativeDesktopScript() {
    final css = nativeDesktopCss.replaceAll('\n', ' ').replaceAll("'", r"\'");
    return '''
    (function() {
      if (window.__nanoWaRailAdapter?.disconnect) window.__nanoWaRailAdapter.disconnect();
      if (window.__nanoWaObserver?.disconnect) window.__nanoWaObserver.disconnect();
      document.documentElement.classList.remove('nano-wa-mobile-shell', 'nano-wa-web-mode');
      document.documentElement.classList.add('nano-wa-desktop-native');
      document.body.classList.remove('nano-view-list', 'nano-view-chat', 'nano-web-chat');
      window.__nanoWaForceList = false;
      window.__nanoWaMarkPanels = null;
      var rm = ['nano-wa-responsive-style', 'nano-wa-web-mode-banner-fix', 'nano-wa-header-back-btn'];
      rm.forEach(function(id) { var n = document.getElementById(id); if (n) n.remove(); });
      document.querySelectorAll('.nano-wa-shell,.nano-wa-rail,.nano-wa-content,.nano-wa-content-inactive,.nano-wa-layout,.nano-wa-list-host,.nano-wa-conversation-host,.nano-wa-drawer-host').forEach(function(n) {
        n.classList.remove('nano-wa-shell','nano-wa-rail','nano-wa-content','nano-wa-content-inactive','nano-wa-layout','nano-wa-list-host','nano-wa-conversation-host','nano-wa-drawer-host');
      });
      var vp = document.querySelector('meta[name="viewport"]');
      if (vp) {
        vp.setAttribute('content', 'width=device-width, initial-scale=1, viewport-fit=cover');
        delete vp.dataset.nanoVariant;
      }
      var st = document.getElementById('nano-wa-desktop-native-style');
      if (!st) {
        st = document.createElement('style');
        st.id = 'nano-wa-desktop-native-style';
        document.head.appendChild(st);
      }
      st.textContent = '$css';
      $hideUpsellHelperJs
      $hostFitHelperJs
      window.__nanoWaHideUpsells();
      window.__nanoWaFitHost();
      window.scrollTo(0, 0);
      document.documentElement.scrollTop = 0;
      if (document.body) document.body.scrollTop = 0;
      if (window.__nanoWaFitListener) window.removeEventListener('resize', window.__nanoWaFitListener);
      window.__nanoWaFitListener = function() { window.__nanoWaFitHost(); };
      window.addEventListener('resize', window.__nanoWaFitListener);
      if (window.__nanoWaDesktopObs?.disconnect) window.__nanoWaDesktopObs.disconnect();
      var timer = null;
      var obs = new MutationObserver(function() {
        if (timer) clearTimeout(timer);
        timer = setTimeout(function() {
          window.__nanoWaHideUpsells();
          window.__nanoWaFitHost();
        }, 200);
      });
      var root = document.getElementById('app') || document.body;
      if (root) obs.observe(root, { childList: true, subtree: true });
      window.__nanoWaDesktopObs = {
        disconnect: function() { if (timer) clearTimeout(timer); obs.disconnect(); }
      };
    })();
    ''';
  }
}
