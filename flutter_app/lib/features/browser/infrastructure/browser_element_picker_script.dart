// browser_element_picker_script.dart — Selector táctil visual de elementos molestos (Element Picker).
//
// QUÉ HACE:
// Inyecta una mira táctil en la página activa que permite tocar cualquier banner, popup o modal,
// resaltarlo con un borde rojo, subir al contenedor padre si hace falta y ocultarlo de forma
// persistente por dominio en [BrowserCustomCosmeticStore].
//
// CÓMO FUNCIONA:
// Registra el handler JS `nanoElementPicked` una sola vez por sesión de WebView, intercepta taps
// en fase de captura (`capture: true`), arma un selector CSS estable y limpia todo al cancelar.
//
// POR QUÉ EXISTE:
// Iguala y supera el *Block Elements* de Brave Android con interfaz táctil nativa (< 165L, SRP).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_custom_cosmetic_store.dart';

/// Controlador del modo mira visual (*Element Picker*) sobre una instancia de `InAppWebView`.
abstract final class BrowserElementPicker {
  static const String _handlerName = 'nanoElementPicked';
  static final Expando<bool> _attached = Expando<bool>('nano_picker_attached');
  static final Expando<ValueChanged<String>> _callbacks = Expando<ValueChanged<String>>('nano_picker_cb');
  static final Expando<String> _hosts = Expando<String>('nano_picker_host');

  /// Inicia el modo de selección táctil en [ctrl] para el dominio de [pageUrl].
  static Future<void> start({
    required InAppWebViewController ctrl,
    required String pageUrl,
    ValueChanged<String>? onRuleSaved,
  }) async {
    final host = BrowserCustomCosmeticStore.normalizeHost(Uri.tryParse(pageUrl)?.host ?? '');
    if (host.isEmpty) return;
    // Actualiza callback y host actuales en cada invocación para evitar cierres obsoletos.
    _callbacks[ctrl] = onRuleSaved;
    _hosts[ctrl] = host;

    if (_attached[ctrl] != true) {
      _attached[ctrl] = true;
      ctrl.addJavaScriptHandler(
        handlerName: _handlerName,
        callback: (args) {
          if (args.isEmpty || args.first is! Map) return null;
          final map = args.first as Map;
          if (map['action']?.toString() != 'hide') return null;
          final sel = (map['selector'] ?? '').toString().trim();
          final fallbackHost = _hosts[ctrl] ?? host;
          final targetHost = BrowserCustomCosmeticStore.normalizeHost((map['host'] ?? fallbackHost).toString());
          if (sel.isEmpty || targetHost.isEmpty) return null;
          unawaited(() async {
            final added = await BrowserCustomCosmeticStore.addRule(targetHost, sel);
            await BrowserCustomCosmeticStore.injectSavedRules(ctrl, 'https://$targetHost/');
            if (added) _callbacks[ctrl]?.call(sel);
          }());
          return true;
        },
      );
    }
    await ctrl.evaluateJavascript(source: _pickerJs);
  }

  static const String _pickerJs = r'''
(function(){
  if (window.__nanoPickerCleanup) { window.__nanoPickerCleanup(); }
  var selected = null;
  var box = document.createElement('div');
  box.id = '__nano_picker_box';
  box.style.cssText = 'position:fixed;z-index:2147483645;pointer-events:none;border:2.5px solid #ef4444;background:rgba(239,68,68,0.18);border-radius:6px;display:none;box-sizing:border-box;';
  var bar = document.createElement('div');
  bar.id = '__nano_picker_bar';
  bar.style.cssText = 'position:fixed;left:12px;right:12px;bottom:16px;z-index:2147483647;background:#111827;color:#f9fafb;padding:10px 12px;border-radius:16px;display:flex;align-items:center;gap:8px;font-family:system-ui,sans-serif;font-size:12.5px;box-shadow:0 10px 28px rgba(0,0,0,0.45);border:1px solid rgba(255,255,255,0.14);';
  // Construye nodos DOM sin innerHTML para cumplir CSP Trusted Types en YouTube/Google.
  function mk(tag, id, text, css) {
    var el = document.createElement(tag);
    el.id = id; el.textContent = text; el.style.cssText = css;
    return el;
  }
  var lbl = mk('span', '__nano_picker_lbl', 'Toca el elemento a ocultar', 'flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;');
  var btnUp = mk('button', '__nano_up', 'Subir', 'background:#374151;color:#fff;border:0;border-radius:9px;padding:6px 9px;font-weight:600;display:none;');
  var btnHide = mk('button', '__nano_hide', 'Ocultar', 'background:#ef4444;color:#fff;border:0;border-radius:9px;padding:6px 11px;font-weight:700;display:none;');
  var btnCancel = mk('button', '__nano_cancel', 'Cerrar', 'background:transparent;color:#d1d5db;border:1px solid #4b5563;border-radius:9px;padding:6px 9px;');
  bar.append(lbl, btnUp, btnHide, btnCancel);
  document.documentElement.appendChild(box);
  document.documentElement.appendChild(bar);

  function buildSelector(el) {
    if (!el || el.nodeType !== 1) return '';
    if (el.id && /^[a-zA-Z][a-zA-Z0-9_-]{1,36}$/.test(el.id) && !/\d{5,}/.test(el.id)) {
      return '#' + CSS.escape(el.id);
    }
    var parts = [];
    var cur = el;
    for (var depth = 0; cur && cur.nodeType === 1 && cur !== document.body && cur !== document.documentElement && depth < 4; depth++) {
      var seg = cur.tagName.toLowerCase();
      if (typeof cur.className === 'string') {
        var cls = cur.className.trim().split(/\s+/).filter(function(c){ return /^[a-zA-Z][a-zA-Z0-9_-]{1,28}$/.test(c) && !/\d{4,}/.test(c); }).slice(0, 2);
        if (cls.length) seg += '.' + cls.map(function(c){ return CSS.escape(c); }).join('.');
      }
      parts.unshift(seg);
      var test = parts.join(' > ');
      try { if (document.querySelectorAll(test).length <= 2) return test; } catch (_) {}
      cur = cur.parentElement;
    }
    return parts.join(' > ');
  }

  function highlight(el) {
    selected = el;
    if (!el) { box.style.display = 'none'; return; }
    var r = el.getBoundingClientRect();
    box.style.left = r.left + 'px'; box.style.top = r.top + 'px';
    box.style.width = Math.max(4, r.width) + 'px'; box.style.height = Math.max(4, r.height) + 'px';
    box.style.display = 'block';
    document.getElementById('__nano_picker_lbl').textContent = buildSelector(el) || el.tagName.toLowerCase();
    document.getElementById('__nano_up').style.display = 'inline-block';
    document.getElementById('__nano_hide').style.display = 'inline-block';
  }

  function onTap(e) {
    if (bar.contains(e.target)) return;
    e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation();
    highlight(e.target);
  }

  function cleanup() {
    document.removeEventListener('click', onTap, true);
    window.removeEventListener('pagehide', cleanup);
    box.remove(); bar.remove();
    delete window.__nanoPickerCleanup;
  }

  document.addEventListener('click', onTap, true);
  window.addEventListener('pagehide', cleanup, { once: true });
  document.getElementById('__nano_up').onclick = function() { if (selected && selected.parentElement && selected.parentElement !== document.body) highlight(selected.parentElement); };
  document.getElementById('__nano_cancel').onclick = cleanup;
  document.getElementById('__nano_hide').onclick = function() {
    if (!selected) return;
    var sel = buildSelector(selected);
    selected.style.setProperty('display', 'none', 'important');
    if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
      window.flutter_inappwebview.callHandler('nanoElementPicked', { action: 'hide', selector: sel, host: location.hostname });
    }
    cleanup();
  };
  window.__nanoPickerCleanup = cleanup;
})();
''';
}
