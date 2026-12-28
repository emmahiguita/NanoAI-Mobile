/// Scripts de sesión, QR y operaciones existentes de WhatsApp Web.
/// Inspeccionan el DOM real; el feed se delega a su observador independiente.
library;

import 'dart:io';
import 'whatsapp_web_conversation_scripts.dart';

final class WhatsAppWebJsBridge {
  const WhatsAppWebJsBridge._();

  /// En iOS (`WKWebView`) WhatsApp Web requiere un User-Agent de Safari macOS;
  /// un User-Agent de Chrome sobre motor WebKit provoca bloqueo de compatibilidad.
  static String get desktopUserAgent => Platform.isIOS
      ? 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
            '(KHTML, like Gecko) Version/17.5 Safari/605.1.15'
      : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36';

  static const String sessionObserverScript = '''
(function() {
  if (window.__nanoWaInjected) return;
  window.__nanoWaInjected = true;

  function notifyFlutter(eventName, data) {
    if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
      window.flutter_inappwebview.callHandler('WhatsAppWebEvent', {
        event: eventName,
        data: data || {}
      });
    }
  }

  function ensureQrStyle(active) {
    try {
      var existing = document.getElementById('nano-wa-qr-style');
      if (!active) {
        if (existing) existing.remove();
        return;
      }
      if (!existing) {
        var style = document.createElement('style');
        style.id = 'nano-wa-qr-style';
        // Centra el QR sin alterar `body.zoom` ni sobreescribir el viewport del adaptador.
        style.innerHTML = 'canvas { max-width: 90vw !important; height: auto !important; margin: 0 auto !important; } div[data-ref] { display: flex !important; justify-content: center !important; }';
        document.head.appendChild(style);
      }
    } catch(e) {}
  }

  var lastStatus = null;
  var lastQrRef = null;
  var checkDelay = 1000;
  function pollSession() {
    var landingContainer = document.querySelector('div[data-ref]');
    var dataRefString = landingContainer ? landingContainer.getAttribute('data-ref') : null;
    var qrCanvas = document.querySelector('canvas[aria-label="Scan this QR code to link a device"]') ||
                   (landingContainer ? landingContainer.querySelector('canvas') : null) ||
                   document.querySelector('canvas');
    var qrImg = landingContainer ? landingContainer.querySelector('img') : null;

    var paneSide = document.querySelector('#pane-side') ||
                   document.querySelector('div[data-testid="chat-list"]');
    if (paneSide) {
      ensureQrStyle(false);
      if (lastStatus !== 'connected') {
        lastStatus = 'connected';
        lastQrRef = null;
        notifyFlutter('status_changed', { status: 'connected' });
      }
      // Vigilancia pasiva cada 4s para detectar desconexión o conflicto sin consumir CPU.
      checkDelay = 4000;
      window.__nanoWaSessionTimer = setTimeout(pollSession, checkDelay);
      return;
    }

    if (qrCanvas || qrImg || dataRefString) {
      ensureQrStyle(true);
      // Evita re-codificar el canvas a PNG base64 cada 1.5s si el QR no ha cambiado.
      if (lastStatus === 'waitingForQr' && dataRefString && dataRefString === lastQrRef) {
        checkDelay = 1500;
        window.__nanoWaSessionTimer = setTimeout(pollSession, checkDelay);
        return;
      }
      if (qrCanvas) {
        try { qrCanvas.scrollIntoView({ block: 'center', behavior: 'instant' }); } catch(e) {}
      }
      var qrDataUrl = null;
      if (qrImg && qrImg.src && qrImg.src.indexOf('data:image') === 0) {
        qrDataUrl = qrImg.src;
      } else if (qrCanvas) {
        try {
          var off = document.createElement('canvas');
          off.width = qrCanvas.width || 264;
          off.height = qrCanvas.height || 264;
          var ctx = off.getContext('2d');
          ctx.drawImage(qrCanvas, 0, 0);
          qrDataUrl = off.toDataURL('image/png');
        } catch(e1) {
          try { qrDataUrl = qrCanvas.toDataURL('image/png'); } catch(e2) {}
        }
      }
      lastStatus = 'waitingForQr';
      lastQrRef = dataRefString;
      notifyFlutter('status_changed', { status: 'waitingForQr', qrDataUrl: qrDataUrl, qrDataRef: dataRefString });
      checkDelay = 1500;
      window.__nanoWaSessionTimer = setTimeout(pollSession, checkDelay);
      return;
    }

    var progress = document.querySelector('progress') ||
                   document.querySelector('[data-testid="visual-loading"]');
    if (progress && lastStatus !== 'syncing') {
      lastStatus = 'syncing';
      notifyFlutter('status_changed', { status: 'syncing' });
    }
    checkDelay = 1200;
    window.__nanoWaSessionTimer = setTimeout(pollSession, checkDelay);
  }
  if (window.__nanoWaSessionTimer) clearTimeout(window.__nanoWaSessionTimer);
  pollSession();

  notifyFlutter('bridge_ready', { time: Date.now() });
})();
''';

  // Fachada compatible: una sola implementación del observador y su cierre.
  static const conversationObserverScript =
      WhatsAppWebConversationScripts.observe;
  static const stopConversationObserverScript =
      WhatsAppWebConversationScripts.stop;

  static const String switchToPhoneCodeScript = '''
(function() {
  try {
    var btn = Array.from(document.querySelectorAll('span, div, button'))
      .find(function(el) {
        var text = (el.innerText || '').toLowerCase();
        return text.indexOf('vincular con el número de teléfono') !== -1 ||
               text.indexOf('link with phone number') !== -1;
      });
    if (btn) {
      btn.click();
      return true;
    }
    return false;
  } catch(e) {
    return false;
  }
})();
''';

  static const String extractPairingCodeScript = '''
(function() {
  try {
    var el = document.querySelector('div[data-pairing-code]') || document.querySelector('[data-testid="pairing-code"]');
    if (el) return el.innerText.trim();
    var all = Array.from(document.querySelectorAll('span, div'));
    for (var i = 0; i < all.length; i++) {
      var txt = (all[i].innerText || '').trim();
      if (/^[A-Z0-9]{4}-[A-Z0-9]{4}\$/.test(txt) || /^[A-Z0-9]{8}\$/.test(txt)) return txt;
    }
    return null;
  } catch(e) { return null; }
})();
''';
}
