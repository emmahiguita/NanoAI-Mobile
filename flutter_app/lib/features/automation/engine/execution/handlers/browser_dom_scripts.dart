// browser_dom_scripts.dart — Scripts JS seguros para automatización real de Nano Browser.
// QUÉ HACE: Provee scripts deterministas para inspeccionar el DOM interactivo, extraer texto
//   renderizado en SPAs, desplazar el viewport, hacer clic y rellenar inputs controlados (React/Vue).
// CÓMO FUNCIONA: Usa el setter nativo del prototipo HTMLInputElement/HTMLTextAreaElement, soporta
//   `<select>` y bloquea campos `password`, tarjetas `cc-*` y botones de compra/pago.
// POR QUÉ EXISTE: Garantiza automatización web 100% funcional y segura en sitios modernos (< 199 líneas).
library;

import 'dart:convert';
import '../../../../browser/domain/browser_dom_action_scripts.dart';
import '../../../../browser/domain/browser_dom_automation_scripts.dart';

/// Catálogo estático de scripts JS aislados para [BrowserDomToolHandler].
class BrowserDomScripts {
  const BrowserDomScripts._();

  /// Inspecciona encabezados, métricas de scroll, inputs/selects y botones visibles.
  static const String inspectDomScript = r'''
(function() {
  try {
    const vis = el => el && el.id !== '__nano_dt_box' && el.id !== '__nano_dt_tip' &&
      (el.offsetParent !== null || el.offsetWidth > 0 || el.offsetHeight > 0);
    const selFor = el => {
      if (el.id) return '#' + CSS.escape(el.id);
      if (el.name) return el.tagName.toLowerCase() + '[name="' + el.name.replace(/"/g, '') + '"]';
      if (el.getAttribute('aria-label')) return '[aria-label="' + el.getAttribute('aria-label').replace(/"/g, '') + '"]';
      if (el.placeholder) return el.tagName.toLowerCase() + '[placeholder="' + el.placeholder.replace(/"/g, '') + '"]';
      return el.tagName.toLowerCase();
    };
    let nextId = 1;
    const inputs = Array.from(document.querySelectorAll('input, textarea, select, [contenteditable="true"]')).filter(vis).slice(0, 30).map(el => {
      const t = (el.type || el.tagName || 'text').toLowerCase(), nid = nextId++;
      el.setAttribute('data-nano-id', String(nid));
      const opts = el.tagName === 'SELECT' ? Array.from(el.options || []).slice(0, 8).map(o => o.text.trim()) : undefined;
      return {
        id: nid, selector: '[data-nano-id="' + nid + '"]', fallbackSelector: selFor(el),
        type: t, name: el.name || el.id || '',
        label: (el.placeholder || el.getAttribute('aria-label') || '').slice(0, 60),
        protected: t === 'password', options: opts
      };
    });
    const actions = Array.from(document.querySelectorAll('button, a[href], input[type="submit"], [role="button"], [role="tab"]')).filter(vis).slice(0, 35).map(el => {
      const nid = nextId++;
      el.setAttribute('data-nano-id', String(nid));
      return {
        id: nid, selector: '[data-nano-id="' + nid + '"]', fallbackSelector: selFor(el),
        tag: el.tagName.toLowerCase(), href: el.getAttribute('href') || undefined,
        text: ((el.innerText || el.value || el.getAttribute('aria-label') || '') + '').replace(/\s+/g, ' ').trim().slice(0, 70)
      };
    }).filter(b => b.text.length > 0);
    const headings = Array.from(document.querySelectorAll('h1, h2, h3')).filter(vis).slice(0, 10).map(h => h.innerText.replace(/\s+/g, ' ').trim().slice(0, 90)).filter(Boolean);
    const docEl = document.scrollingElement || document.documentElement;
    return JSON.stringify({
      title: document.title || '', url: location.href || '',
      scrollY: Math.round(window.scrollY || 0),
      maxScrollY: Math.max(0, Math.round((docEl?.scrollHeight || 0) - window.innerHeight)),
      headings, inputs, actions
    });
  } catch (e) { return JSON.stringify({ error: String(e) }); }
})();
''';

  /// Extrae el contenido textual real ya renderizado por SPAs (React/Vue/Next) omitiendo scripts.
  static const String extractReadablePageScript = r'''
(function() {
  try {
    const clone = (document.querySelector('main, article, [role="main"]') || document.body)?.cloneNode(true);
    if (!clone) return JSON.stringify({ title: document.title || '', url: location.href || '', text: '' });
    clone.querySelectorAll('script, style, noscript, svg, #__nano_dt_box, #__nano_dt_tip').forEach(n => n.remove());
    const text = (clone.innerText || '').replace(/\n{3,}/g, '\n\n').trim().slice(0, 7500);
    const links = Array.from(document.querySelectorAll('a[href]')).slice(0, 15).map(a => ({
      text: (a.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 60),
      href: a.href
    })).filter(l => l.text && /^https?:/i.test(l.href));
    return JSON.stringify({ title: document.title || '', url: location.href || '', text, links });
  } catch (e) { return JSON.stringify({ error: String(e) }); }
})();
''';

  /// Verifica si un selector CSS existe y tiene dimensiones visibles en el DOM activo.
  static String buildWaitForScript({required String selector}) => '''
(function() {
  try {
    ${BrowserDomAutomationScripts.deepFinderJs}
    const el = __nanoFind(${jsonEncode(selector)});
    const vis = el && (el.offsetParent !== null || el.offsetWidth > 0 || el.offsetHeight > 0);
    return JSON.stringify({ found: !!vis, url: location.href || '' });
  } catch (e) { return JSON.stringify({ found: false, error: String(e) }); }
})();
''';

  /// Rellena inputs controlados (React/Vue), `<select>` o `contenteditable` bloqueando secretos.
  static String buildFillFormScript({
    required String selector,
    required String value,
    bool submit = false,
  }) => BrowserDomActionScripts.buildFillFormScript(
    selector: selector,
    value: value,
    submit: submit,
  );

  /// Ejecuta clic desplazando primero el nodo a pantalla y bloqueando botones de compra/pago.
  static String buildClickScript({required String selector}) =>
      BrowserDomActionScripts.buildClickScript(selector: selector);

  /// Desplaza el viewport del navegador o hace scroll directo hasta un selector CSS.
  static String buildScrollScript({
    required String direction,
    String? selector,
    int pixels = 520,
  }) => '''
(function() {
  try {
    const sel = ${jsonEncode(selector ?? '')};
    if (sel) {
      const el = document.querySelector(sel);
      if (!el) return JSON.stringify({ ok: false, reason: 'Selector no encontrado: ' + sel });
      el.scrollIntoView({ block: 'center', behavior: 'smooth' });
    } else {
      const d = ${jsonEncode(direction.toLowerCase())}, px = $pixels;
      if (d === 'top') window.scrollTo({ top: 0, behavior: 'smooth' });
      else if (d === 'bottom') window.scrollTo({ top: document.documentElement.scrollHeight, behavior: 'smooth' });
      else window.scrollBy({ top: d === 'up' ? -px : px, behavior: 'smooth' });
    }
    const docEl = document.scrollingElement || document.documentElement;
    const maxY = Math.max(0, Math.round((docEl?.scrollHeight || 0) - window.innerHeight));
    const curY = Math.round(window.scrollY || 0);
    return JSON.stringify({ ok: true, scrollY: curY, maxScrollY: maxY, atBottom: curY >= maxY - 4 });
  } catch (e) { return JSON.stringify({ ok: false, reason: String(e) }); }
})();
''';
}
