// browser_dom_action_scripts.dart — Scripts JS compartidos para clic y relleno seguro (< 110 líneas).
// QUÉ HACE: Centraliza `buildFillFormScript` (React/Vue/Select) y `buildClickScript` usando
//   [BrowserDomAutomationScripts.deepFinderJs] con soporte de `@id` y Shadow DOM abierto.
// CÓMO FUNCIONA: Bloquea campos `password`/`cc-*` y botones de compra/pago antes de mutar.
// POR QUÉ EXISTE: Fuente única de verdad (DRY) entre `BrowserDomToolHandler` y la UI DevTools.
library;

import 'dart:convert';
import 'browser_dom_automation_scripts.dart';

abstract final class BrowserDomActionScripts {
  /// Rellena inputs controlados (React/Vue), `<select>` o `contenteditable` bloqueando secretos.
  static String buildFillFormScript({
    required String selector,
    required String value,
    bool submit = false,
  }) {
    final selJson = jsonEncode(BrowserDomAutomationScripts.normalizeSelector(selector));
    final valJson = jsonEncode(value);
    return '''
(function() {
  try {
    ${BrowserDomAutomationScripts.deepFinderJs}
    const s = $selJson, v = $valJson, el = __nanoFind(s);
    if (!el) return JSON.stringify({ ok: false, reason: 'No se encontró el campo: ' + s });
    const type = (el.type || '').toLowerCase(), auto = (el.autocomplete || '').toLowerCase();
    if (type === 'password' || auto.startsWith('cc-') || s.toLowerCase().includes('password')) {
      return JSON.stringify({ ok: false, blocked: true, reason: 'Bloqueado: prohibido rellenar contraseñas o tarjetas.' });
    }
    el.scrollIntoView({ block: 'center', behavior: 'instant' });
    el.focus();
    if (el.tagName === 'SELECT') {
      const opt = Array.from(el.options).find(o => o.value === v || o.text.toLowerCase().includes(v.toLowerCase()));
      if (!opt) return JSON.stringify({ ok: false, reason: 'Opción no encontrada en <select>: ' + v });
      el.value = opt.value;
    } else if (el.isContentEditable) {
      el.innerText = v;
    } else {
      const proto = el instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
      const setter = Object.getOwnPropertyDescriptor(proto, 'value')?.set;
      if (setter) setter.call(el, v); else el.value = v;
    }
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    if (${submit ? 'true' : 'false'}) {
      el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', keyCode: 13, bubbles: true }));
      if (el.form && !/comprar|pagar|checkout|buy|order/i.test(el.form.innerText || '')) el.form.requestSubmit();
    }
    return JSON.stringify({ ok: true, selector: s, tag: el.tagName.toLowerCase() });
  } catch (e) { return JSON.stringify({ ok: false, reason: String(e) }); }
})();
''';
  }

  /// Ejecuta clic desplazando primero el nodo a pantalla y bloqueando botones de compra/pago.
  static String buildClickScript({required String selector}) => '''
(function() {
  try {
    ${BrowserDomAutomationScripts.deepFinderJs}
    const s = ${jsonEncode(selector)}, el = __nanoFind(s);
    if (!el) return JSON.stringify({ ok: false, reason: 'Elemento no encontrado: ' + s });
    const label = ((el.innerText || el.value || el.getAttribute('aria-label') || s) + '').trim();
    if (/comprar|pagar|checkout|buy now|place order|transferir|eliminar cuenta/i.test(label)) {
      return JSON.stringify({ ok: false, blocked: true, reason: 'Compuerta anti-pago activada en "' + label.slice(0, 50) + '"' });
    }
    el.scrollIntoView({ block: 'center', behavior: 'instant' });
    el.click();
    return JSON.stringify({ ok: true, label: label.slice(0, 60) });
  } catch (e) { return JSON.stringify({ ok: false, reason: String(e) }); }
})();
''';
}
