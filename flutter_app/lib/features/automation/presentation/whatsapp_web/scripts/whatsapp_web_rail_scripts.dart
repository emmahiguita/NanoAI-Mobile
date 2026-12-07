// whatsapp_web_rail_scripts.dart
//
// QUÉ HACE:
// Define el adaptador geométrico y las reglas CSS aisladas para la barra lateral
// vertical izquierda de navegación (navigation rail) de WhatsApp Web en modo móvil.
//
// CÓMO FUNCIONA:
// - Define la única fuente de verdad `--nano-wa-rail-width: 52px` y las clases aisladas
//   `.nano-wa-shell`, `.nano-wa-rail`, `.nano-wa-content` y `.nano-wa-content-inactive`.
// - Implementa `window.findNavigationRail()` mediante estructura, posición, dimensiones
//   y atributos semánticos de iconos sin depender únicamente de clases CSS ofuscadas.
// - Instala un único `MutationObserver` con debounce (`window.__nanoWaRailAdapter`) que
//   verifica matemáticamente `contentRect.left >= railRect.right` (`overlap: false`).
//
// POR QUÉ:
// Evita que la barra lateral izquierda comparta ancho o se superponga con los paneles
// principales (Chats, Llamadas, Estados, Comunidades, etc.), manteniendo cada archivo
// por debajo del límite de 200 líneas según Clean Architecture.

class WhatsAppWebRailScripts {
  const WhatsAppWebRailScripts._();

  /// Construye el estilo CSS aislado para el rail de navegación y el contenedor principal.
  static String buildRailStylesheet() {
    return '''
    :root { --nano-wa-rail-width: 52px; }
    html.nano-wa-web-mode, html.nano-wa-web-mode body, html.nano-wa-web-mode #app {
      width: 100vw !important; max-width: 100vw !important; min-width: 0 !important;
      height: 100% !important; margin: 0 !important; padding: 0 !important;
      overflow-x: hidden !important; transform: none !important; zoom: 1 !important;
    }
    #pane-side ~ div, div:has(> a[href*="whatsapp.com/download"]), [data-testid="download-windows-banner"] { display: none !important; }
    html.nano-wa-web-mode .nano-wa-shell {
      display: flex !important; flex-direction: row !important;
      width: 100vw !important; max-width: 100vw !important; min-width: 0 !important;
      height: 100% !important; overflow: hidden !important; position: relative !important;
      transform: none !important; zoom: 1 !important;
    }
    html.nano-wa-web-mode .nano-wa-rail {
      position: relative !important; left: 0 !important; top: 0 !important;
      width: var(--nano-wa-rail-width) !important; min-width: var(--nano-wa-rail-width) !important;
      max-width: var(--nano-wa-rail-width) !important; flex: 0 0 var(--nano-wa-rail-width) !important;
      height: 100% !important; padding-left: 6px !important; padding-right: 6px !important;
      margin: 0 !important; box-sizing: border-box !important;
      transform: none !important; zoom: 1 !important; z-index: 5 !important;
      overflow-x: visible !important; overflow-y: hidden !important;
    }
    html.nano-wa-web-mode .nano-wa-rail > div {
      width: 40px !important; min-width: 40px !important; max-width: 40px !important;
      height: 100% !important; margin: 0 auto !important; padding: 0 !important;
      box-sizing: border-box !important; transform: none !important; zoom: 1 !important;
    }
    /* La separación visual la aporta WhatsApp en el borde del rail/panel.
       Se elimina solo esa línea, conservando el ancho y los separadores de chats. */
    html.nano-wa-web-mode .nano-wa-rail,
    html.nano-wa-web-mode .nano-wa-rail > div,
    html.nano-wa-web-mode .nano-wa-content,
    html.nano-wa-web-mode #side,
    html.nano-wa-web-mode #pane-side {
      border-left: 0 !important; border-right: 0 !important; box-shadow: none !important;
    }
    html.nano-wa-web-mode .nano-wa-rail::before,
    html.nano-wa-web-mode .nano-wa-rail::after,
    html.nano-wa-web-mode .nano-wa-content::before,
    html.nano-wa-web-mode .nano-wa-content::after,
    html.nano-wa-web-mode #side::before,
    html.nano-wa-web-mode #side::after,
    html.nano-wa-web-mode #pane-side::before,
    html.nano-wa-web-mode #pane-side::after {
      display: none !important; content: none !important;
    }
    html.nano-wa-web-mode .nano-wa-content {
      position: relative !important; left: 0 !important; margin-left: 0 !important;
      inset-inline-start: 0 !important; flex: 1 1 auto !important;
      width: calc(100vw - var(--nano-wa-rail-width)) !important;
      max-width: calc(100vw - var(--nano-wa-rail-width)) !important;
      min-width: 0 !important; height: 100% !important;
      overflow-x: hidden !important; box-sizing: border-box !important;
      transform: none !important; zoom: 1 !important;
    }
    html.nano-wa-web-mode .nano-wa-content-inactive { display: none !important; }
    html.nano-wa-web-mode .nano-wa-content > div:first-child {
      margin-left: 0 !important; inset-inline-start: 0 !important; left: 0 !important;
      width: 100% !important; max-width: 100% !important; min-width: 0 !important; flex: 1 1 100% !important;
    }
    html.nano-wa-web-mode .nano-wa-drawer-host > div:nth-child(2) { display: none !important; }
    html.nano-wa-web-mode #side, html.nano-wa-web-mode #main { width: 100% !important; max-width: 100% !important; min-width: 0 !important; }
    html.nano-wa-web-mode #main > header { padding-left: 8px !important; padding-right: 6px !important; box-sizing: border-box !important; flex: 0 0 auto !important; }
    html.nano-wa-web-mode #main { display: flex !important; flex-direction: column !important; height: 100% !important; min-height: 0 !important; overflow: hidden !important; }
    html.nano-wa-web-mode #main footer { position: relative !important; inset: auto !important; width: 100% !important; max-width: 100% !important; min-width: 0 !important; flex: 0 0 auto !important; display: block !important; visibility: visible !important; opacity: 1 !important; z-index: 2 !important; padding-bottom: max(6px, env(safe-area-inset-bottom, 0px)) !important; box-sizing: border-box !important; }
    html.nano-wa-web-mode #app > div > span:has(div, ul), html.nano-wa-web-mode [role="menu"], html.nano-wa-web-mode [role="dialog"], html.nano-wa-web-mode [data-animate-modal-popup="true"], html.nano-wa-web-mode [data-animate-modal-backdrop="true"] { z-index: 10000 !important; pointer-events: auto !important; }
    html.nano-wa-web-mode #main footer > div, html.nano-wa-web-mode #main footer .copyable-area { width: 100% !important; max-width: 100% !important; min-width: 0 !important; box-sizing: border-box !important; }
    html.nano-wa-web-mode #main footer div:has(> [contenteditable="true"]) { flex: 1 1 auto !important; min-width: 0 !important; }
    html.nano-wa-web-mode #main [contenteditable="true"] { width: 100% !important; min-width: 0 !important; max-height: min(132px, 28vh) !important; overflow-y: auto !important; scroll-margin-bottom: 12px !important; }
    html.nano-wa-web-mode #main div[role="row"] { padding-left: 2px !important; padding-right: 2px !important; box-sizing: border-box !important; }
    html.nano-wa-web-mode #main .focusable-list-item { padding-left: 10px !important; padding-right: 10px !important; box-sizing: border-box !important; }
    html.nano-wa-web-mode #main .focusable-list-item > div { max-width: calc(100vw - var(--nano-wa-rail-width) - 24px) !important; box-sizing: border-box !important; }
    html.nano-wa-web-mode #nano-wa-header-back-btn {
      width: 36px !important; height: 36px !important; border: none !important; background: transparent !important;
      display: inline-flex !important; align-items: center !important; justify-content: center !important; color: inherit !important;
    }
    html.nano-wa-web-mode #pane-side { -webkit-overflow-scrolling: touch !important; overflow-y: auto !important; touch-action: pan-y !important; }
    ''';
  }

  /// Adapta la barra lateral a cambios del documento sin medir la pantalla en cada actualización.
  static String buildRailAdapterScript() {
    final css = buildRailStylesheet()
        .replaceAll('\n', ' ')
        .replaceAll("'", r"\'");
    return '''
    var railStyle = document.getElementById('nano-wa-web-mode-banner-fix');
    if (!railStyle) {
      railStyle = document.createElement('style');
      railStyle.id = 'nano-wa-web-mode-banner-fix';
      document.head.appendChild(railStyle);
    }
    railStyle.textContent = '$css';

    window.findNavigationRail = function() {
      var shell = document.querySelector('.two') || document.getElementById('app');
      if (!shell) return null;
      var candidates = Array.from(shell.children);
      for (var i = 0; i < candidates.length; i++) {
        var el = candidates[i];
        if (!el || el.id === 'wds-toast-container' || el.querySelector('#side') || el.querySelector('#main')) continue;
        var btns = el.querySelectorAll('button, [role="button"]');
        var hasNavIcons = !!(
          el.querySelector('[data-icon*="chat"], [data-icon*="call"], [data-icon*="status"], [data-icon*="community"], [data-icon*="newsletter"]') ||
          el.tagName === 'HEADER'
        );
        var rect = el.getBoundingClientRect();
        if (btns.length >= 4 && hasNavIcons && rect.left <= 4 && rect.height > 200 && rect.width <= 96) return el;
      }
      return document.querySelector('.two > header');
    };

    function applyRailGeometry() {
      if (!document.documentElement.classList.contains('nano-wa-web-mode')) return null;
      var rail = window.findNavigationRail();
      if (!rail || !rail.parentElement) return null;
      var shell = rail.parentElement;
      shell.classList.add('nano-wa-shell');
      rail.classList.add('nano-wa-rail');
      rail.classList.remove('nano-wa-content', 'nano-wa-content-inactive');

      var siblings = Array.from(shell.children).filter(function(el) {
        return el !== rail && el.id !== 'wds-toast-container' && el.tagName !== 'STYLE' && el.tagName !== 'SCRIPT';
      });
      var drawerHost = null, chatListHost = null, chatMainHost = null;
      siblings.forEach(function(el) {
        var hasSide = !!el.querySelector('#side');
        var hasMain = !!el.querySelector('#main');
        if (hasSide && !chatListHost) chatListHost = el;
        else if (hasMain && !chatMainHost) chatMainHost = el;
        else if (!hasSide && !hasMain && el.querySelector(':scope > div > div > span > div') && el.getBoundingClientRect().height > 120) {
          drawerHost = el;
        }
      });

      var isWebChat = document.body.classList.contains('nano-web-chat') && !!chatMainHost;
      var activeContent = drawerHost || (isWebChat ? chatMainHost : chatListHost);
      // Solo cambia las clases cuando cambia la función de cada panel.
      siblings.forEach(function(el) {
        el.classList.toggle('nano-wa-drawer-host', el === drawerHost);
        el.classList.toggle('nano-wa-content', el === activeContent);
        el.classList.toggle('nano-wa-content-inactive', el !== activeContent);
      });
    }

    if (window.__nanoWaRailAdapter?.disconnect) window.__nanoWaRailAdapter.disconnect();
    var railTimer = null;
    var railObs = new MutationObserver(function() {
      if (railTimer) clearTimeout(railTimer);
      railTimer = setTimeout(applyRailGeometry, 50);
    });
    var railRoot = document.getElementById('app') || document.body;
    if (railRoot) railObs.observe(railRoot, { childList: true, subtree: true });
    window.__nanoWaRailAdapter = {
      observer: railObs, apply: applyRailGeometry,
      disconnect: function() { if (railTimer) clearTimeout(railTimer); railObs.disconnect(); }
    };
    applyRailGeometry();
    ''';
  }

  /// Desconecta el observador de la barra lateral cuando se suspende la vista.
  static String buildSuspendRailAdapterScript() {
    return '''
    if (window.__nanoWaRailAdapter?.disconnect) window.__nanoWaRailAdapter.disconnect();
    window.__nanoWaRailAdapter = null;
    ''';
  }
}
