// whatsapp_web_touch_scripts.dart
//
// QUÉ HACE:
// Genera los scripts JavaScript que implementan el desplazamiento cinético táctil
// (momentum scrolling) y la discriminación de gestos táctiles (drag vs tap) para la lista de chats.
//
// CÓMO FUNCIONA:
// - buildTouchScrollerScript: Enlaza escuchadores touchstart, touchmove y touchend sobre #pane-side.
//   Calcula la velocidad del desplazamiento del dedo y aplica desaceleración con requestAnimationFrame
//   para lograr un deslizamiento suave e inercial nativo de 60/120 FPS.
//   Discrimina entre desplazamientos (arrastres > 6px) y pulsaciones reales para evitar
//   que un swipe para scrollear active accidentalmente la apertura de un chat.
// - buildSuspendTouchScript: Remueve los escuchadores táctiles y cancela animaciones activas.
//
// POR QUÉ:
// Aplica el principio de Responsabilidad Única (SRP) de Clean Architecture aislando la
// gestión física de gestos táctiles. Mantiene el código altamente testeable y bajo 200 líneas.

class WhatsAppWebTouchScripts {
  const WhatsAppWebTouchScripts._();

  /// Inyecta el controlador de desplazamiento táctil inercial para la lista de contactos (#pane-side).
  static String buildTouchScrollerScript() {
    return '''
    (function() {
      var pane = document.getElementById('pane-side');
      if (!pane || pane.__nanoTouchBound) return;
      pane.__nanoTouchBound = true;

      var startY = 0, lastY = 0, lastTime = 0, velocityY = 0;
      var isDragging = false, dragEndTime = 0;
      pane.__nanoTouchAnimId = null;

      var onStart = function(e) {
        if (e.touches.length !== 1) return;
        if (pane.__nanoTouchAnimId) { cancelAnimationFrame(pane.__nanoTouchAnimId); pane.__nanoTouchAnimId = null; }
        startY = e.touches[0].clientY;
        lastY = startY;
        lastTime = Date.now();
        velocityY = 0;
        isDragging = false;
      };
      var onMove = function(e) {
        if (e.touches.length !== 1) return;
        var currentY = e.touches[0].clientY;
        var deltaY = currentY - lastY;
        var now = Date.now();
        var dt = now - lastTime || 1;
        if (Math.abs(currentY - startY) > 6) {
          isDragging = true;
          window.__nanoIsScrolling = true;
        }
        if (isDragging) {
          pane.scrollTop -= deltaY;
          velocityY = deltaY / dt;
          lastY = currentY;
          lastTime = now;
        }
      };
      var onEnd = function() {
        if (!isDragging) {
          window.__nanoIsScrolling = false;
          return;
        }
        dragEndTime = Date.now();
        setTimeout(function() { window.__nanoIsScrolling = false; }, 220);
        var currentVelocity = velocityY * 16;
        var step = function() {
          if (Math.abs(currentVelocity) > 0.4) {
            pane.scrollTop -= currentVelocity;
            currentVelocity *= 0.94;
            pane.__nanoTouchAnimId = requestAnimationFrame(step);
          } else {
            pane.__nanoTouchAnimId = null;
          }
        };
        pane.__nanoTouchAnimId = requestAnimationFrame(step);
      };
      var onClick = function(e) {
        if (window.__nanoIsScrolling || Date.now() - dragEndTime < 250) {
          e.stopPropagation();
          e.preventDefault();
        }
      };
      pane.__nanoTouchHandlers = { start: onStart, move: onMove, end: onEnd, click: onClick };
      pane.addEventListener('touchstart', onStart, { passive: true });
      pane.addEventListener('touchmove', onMove, { passive: true });
      pane.addEventListener('touchend', onEnd, { passive: true });
      pane.addEventListener('click', onClick, true);
    })();
    ''';
  }

  /// Coordina con Flutter el cierre nativo del teclado antes de abrir el menú `+` sin `window.resize`.
  static String buildAttachMenuGuardScript() {
    return '''
    (function() {
      function isEditable(el) {
        return !!(el && (el.isContentEditable || el.tagName === 'INPUT' || el.tagName === 'TEXTAREA'));
      }
      function findAttachBtn(node) {
        var el = node && node.closest && node.closest('#main footer button, #main footer [role="button"]');
        if (!el) return null;
        // Excluye explícitamente el botón de emojis/stickers/GIF para no abrir `+` por error.
        if (el.querySelector('[data-icon*="smiley"], [data-icon*="emoji"], [data-icon*="sticker"], [data-icon*="gif"], [data-icon*="ptt"], [data-icon*="mic"], [data-icon*="send"]')) {
          return null;
        }
        if (el.querySelector('[data-icon*="plus"], [data-icon*="attach"], [data-icon*="clip"]')) return el;
        var lbl = (el.getAttribute('aria-label') || el.getAttribute('title') || '').toLowerCase();
        if (lbl.indexOf('adjuntar') !== -1 || lbl.indexOf('attach') !== -1 || lbl.indexOf('anexar') !== -1 || lbl.indexOf('plus') !== -1) return el;
        var svgTitle = (el.querySelector('svg title')?.textContent || '').toLowerCase();
        if (svgTitle.indexOf('plus') !== -1 || svgTitle.indexOf('attach') !== -1) return el;
        return null;
      }
      window.__nanoOpenAttachMenu = function() {
        var all = document.querySelectorAll('#main footer button, #main footer [role="button"]');
        for (var i = 0; i < all.length; i++) {
          var live = findAttachBtn(all[i]);
          if (live) {
            try {
              if (typeof PointerEvent === 'function') {
                live.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, cancelable: true }));
                live.dispatchEvent(new PointerEvent('pointerup', { bubbles: true, cancelable: true }));
              }
            } catch (_) {}
            live.click();
            return true;
          }
        }
        return false;
      };
      if (window.__nanoAttachGuardBound) return;
      window.__nanoAttachGuardBound = true;
      var waitingKb = false;
      document.addEventListener('pointerdown', function(ev) {
        if (waitingKb || !ev.isTrusted) return;
        var btn = findAttachBtn(ev.target);
        if (!btn) return;
        if (!window.__nanoKbOpen && !isEditable(document.activeElement)) return;
        ev.preventDefault();
        ev.stopPropagation();
        waitingKb = true;
        try { if (document.activeElement) document.activeElement.blur(); } catch (_) {}
        if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
          window.flutter_inappwebview.callHandler('WhatsAppHideKeyboardAndAttach');
        }
        setTimeout(function() { waitingKb = false; }, 600);
      }, true);
      document.addEventListener('click', function(ev) {
        if (!waitingKb || !ev.isTrusted) return;
        if (findAttachBtn(ev.target)) {
          ev.preventDefault();
          ev.stopPropagation();
        }
      }, true);
      // Garantiza foco nativo en iOS WKWebView al tocar la barra de escritura (Lexical).
      document.addEventListener('touchend', function(ev) {
        if (!ev.isTrusted || !ev.target || !ev.target.closest) return;
        var footer = ev.target.closest('#main footer');
        if (!footer || ev.target.closest('button, [role="button"]')) return;
        var ed = footer.querySelector('[contenteditable="true"]');
        if (ed && document.activeElement !== ed) { try { ed.focus(); } catch (_) {} }
      }, { passive: true, capture: true });
    })();
    ''';
  }

  /// Limpia los observadores, listeners registrados y animaciones al suspender la pantalla.
  static String buildSuspendTouchScript() {
    return '''
    var pane = document.getElementById('pane-side');
    if (pane) {
      if (pane.__nanoTouchAnimId) { cancelAnimationFrame(pane.__nanoTouchAnimId); pane.__nanoTouchAnimId = null; }
      var h = pane.__nanoTouchHandlers;
      if (h) {
        pane.removeEventListener('touchstart', h.start, { passive: true });
        pane.removeEventListener('touchmove', h.move, { passive: true });
        pane.removeEventListener('touchend', h.end, { passive: true });
        pane.removeEventListener('click', h.click, true);
        pane.__nanoTouchHandlers = null;
      }
      pane.__nanoTouchBound = false;
    }
    window.__nanoIsScrolling = false;
    ''';
  }
}
