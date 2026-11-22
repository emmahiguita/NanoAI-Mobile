// browser_dom_scripts.dart — Scripts JS aislados para automatización DOM en Nano Browser.
// QUÉ HACE: Provee los scripts inyectables de inspección DOM, relleno de formularios
//   con bloqueo de campos sensibles y clic con compuerta anti-compra/pago.
// POR QUÉ: Separación SRP entre el runtime JS de WebView y el handler Dart (< 199 líneas).
library;

import 'dart:convert';

/// Scripts JavaScript acotados y seguros para `BrowserDomToolHandler`.
class BrowserDomScripts {
  const BrowserDomScripts._();

  /// Script de inspección de inputs y botones visibles (omite valores de contraseñas).
  static const String inspectDomScript = '''
(function() {
  try {
    var vis = function(el) {
      return el && (el.offsetParent !== null || el.offsetWidth > 0 || el.offsetHeight > 0);
    };
    var selFor = function(el) {
      if (el.id) return '#' + el.id;
      if (el.name) return el.tagName.toLowerCase() + '[name="' + el.name.replace(/"/g, '') + '"]';
      if (el.getAttribute('aria-label')) return '[aria-label="' + el.getAttribute('aria-label').replace(/"/g, '') + '"]';
      if (el.placeholder) return 'input[placeholder="' + el.placeholder.replace(/"/g, '') + '"]';
      return el.tagName.toLowerCase();
    };
    var nextId = 1;
    var inputs = Array.from(document.querySelectorAll('input, textarea, select')).filter(vis).slice(0, 25).map(function(el) {
      var t = (el.type || el.tagName || 'text').toLowerCase();
      var nid = nextId++;
      el.setAttribute('data-nano-id', String(nid));
      return {
        id: nid,
        selector: '[data-nano-id="' + nid + '"]',
        fallbackSelector: selFor(el),
        type: t,
        name: el.name || el.id || '',
        label: (el.placeholder || el.getAttribute('aria-label') || '').substring(0, 60),
        protected: t === 'password'
      };
    });
    var buttons = Array.from(document.querySelectorAll('button, a[href], input[type="submit"], [role="button"]')).filter(vis).slice(0, 30).map(function(el) {
      var nid = nextId++;
      el.setAttribute('data-nano-id', String(nid));
      return {
        id: nid,
        selector: '[data-nano-id="' + nid + '"]',
        fallbackSelector: selFor(el),
        tag: el.tagName.toLowerCase(),
        text: ((el.innerText || el.value || el.getAttribute('aria-label') || '') + '').replace(/\\s+/g, ' ').trim().substring(0, 60)
      };
    }).filter(function(b) { return b.text.length > 0; });
    return JSON.stringify({
      title: document.title || '',
      url: location.href || '',
      inputs: inputs,
      actions: buttons
    });
  } catch (e) {
    return JSON.stringify({ error: String(e) });
  }
})();
''';

  /// Verifica si un selector CSS existe y es visible en el DOM activo.
  static String buildWaitForScript({required String selector}) {
    final safeSel = jsonEncode(selector);
    return '''
(function() {
  try {
    var el = document.querySelector($safeSel);
    var vis = el && (el.offsetParent !== null || el.offsetWidth > 0 || el.offsetHeight > 0);
    return JSON.stringify({ found: !!vis, url: location.href || '' });
  } catch (e) {
    return JSON.stringify({ found: false, error: String(e) });
  }
})();
''';
  }

  /// Construye el script para rellenar un campo bloqueando `password` y `cc-*`.
  static String buildFillFormScript({
    required String selector,
    required String value,
  }) {
    final selJson = jsonEncode(selector);
    final valJson = jsonEncode(value);
    return '''
(function() {
  try {
    var s = $selJson;
    var v = $valJson;
    var el = document.querySelector(s) ||
             document.querySelector('[name="' + s.replace(/"/g, '') + '"]') ||
             document.querySelector('[placeholder*="' + s.replace(/"/g, '') + '"]');
    if (!el) return JSON.stringify({ ok: false, reason: 'No se encontró el campo: ' + s });
    var type = (el.type || '').toLowerCase();
    var auto = (el.autocomplete || '').toLowerCase();
    if (type === 'password' || auto.indexOf('cc-') === 0 || s.toLowerCase().indexOf('password') !== -1) {
      return JSON.stringify({ ok: false, blocked: true, reason: 'Bloqueado por seguridad: prohibido rellenar contraseñas o tarjetas.' });
    }
    el.focus();
    if (el.isContentEditable) { el.innerText = v; } else { el.value = v; }
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    return JSON.stringify({ ok: true, selector: s, tag: el.tagName.toLowerCase() });
  } catch (e) {
    return JSON.stringify({ ok: false, reason: String(e) });
  }
})();
''';
  }

  /// Construye el script para activar un elemento bloqueando botones de compra/pago.
  static String buildClickScript({required String selector}) {
    final selJson = jsonEncode(selector);
    return '''
(function() {
  try {
    var s = $selJson;
    var el = null;
    try { el = document.querySelector(s); } catch (_) {}
    if (!el) {
      var cand = Array.from(document.querySelectorAll('button, a, input[type="submit"], [role="button"]'));
      el = cand.find(function(c) {
        var t = ((c.innerText || c.value || c.getAttribute('aria-label') || '') + '').toLowerCase();
        return t.indexOf(s.toLowerCase()) !== -1;
      });
    }
    if (!el) return JSON.stringify({ ok: false, reason: 'Elemento no encontrado: ' + s });
    var label = ((el.innerText || el.value || el.getAttribute('aria-label') || s) + '').trim();
    var lower = label.toLowerCase();
    var danger = ['comprar', 'pagar', 'checkout', 'buy now', 'place order', 'transferir', 'eliminar cuenta'];
    for (var i = 0; i < danger.length; i++) {
      if (lower.indexOf(danger[i]) !== -1) {
        return JSON.stringify({ ok: false, blocked: true, reason: 'Compuerta de compra/pago activada en "' + label + '"' });
      }
    }
    el.click();
    return JSON.stringify({ ok: true, label: label.substring(0, 60) });
  } catch (e) {
    return JSON.stringify({ ok: false, reason: String(e) });
  }
})();
''';
  }
}
