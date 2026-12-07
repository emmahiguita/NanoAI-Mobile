// browser_dom_automation_scripts.dart — Scripts JS avanzados con Shadow DOM y extracción estructurada (< 195 líneas).
// QUÉ HACE: Provee recorrido recursivo de Shadow DOM con indexado `[data-nano-id]` (`@1`, `@2`...),
//   extracción estructurada de tablas/formularios/enlaces/medios, eventos `hover`, teclado y eval JS.
// CÓMO FUNCIONA: Usa `_deepResolveJs` para localizar `@id`, CSS o texto dentro de light DOM y
//   `shadowRoot` abiertos con sanitización `jsonEncode(...)` y salida JSON determinista.
// POR QUÉ EXISTE: Comparte automatización web 100% real entre el agente y la UI DevTools sin ciclos.
library;

import 'dart:convert';

abstract final class BrowserDomAutomationScripts {
  /// Convierte índices `@12` devueltos por `inspectInteractiveDeepScript` a `[data-nano-id="12"]`.
  static String normalizeSelector(String raw) {
    final t = raw.trim();
    if (RegExp(r'^@\d+$').hasMatch(t)) {
      return '[data-nano-id="${t.substring(1)}"]';
    }
    return t;
  }

  /// Helper JS interno que busca un selector CSS o texto en DOM + `shadowRoot` abiertos (hasta profundidad 5).
  static const String deepFinderJs = r'''
const __nanoFind = (raw) => {
  const s = (raw || '').trim();
  const norm = /^@\d+$/.test(s) ? '[data-nano-id="' + s.slice(1) + '"]' : s;
  const roots = [document];
  const queue = [document];
  for (let i = 0; i < queue.length && roots.length < 180; i++) {
    const r = queue[i];
    try {
      for (const el of r.querySelectorAll('*')) {
        if (el.shadowRoot) { roots.push(el.shadowRoot); queue.push(el.shadowRoot); }
      }
    } catch (_) {}
  }
  for (const r of roots) {
    try { const hit = r.querySelector(norm); if (hit) return hit; } catch (_) {}
  }
  const low = norm.toLowerCase();
  for (const r of roots) {
    try {
      const cand = Array.from(r.querySelectorAll('button,a,input,textarea,select,[role="button"],[role="tab"],[role="menuitem"]'));
      const hit = cand.find(c => ((c.innerText || c.value || c.placeholder || c.getAttribute('aria-label') || c.name || '') + '').toLowerCase().includes(low));
      if (hit) return hit;
    } catch (_) {}
  }
  return null;
};''';

  /// Inspecciona controles interactivos atravesando también `shadowRoot` abiertos.
  static const String inspectInteractiveDeepScript = r'''
(function() {
  try {
    const allEls = [];
    const walk = (root, d) => {
      if (!root || d > 5 || allEls.length > 450) return;
      for (const el of Array.from(root.querySelectorAll ? root.querySelectorAll('*') : [])) {
        if (el.id === '__nano_dt_box' || el.id === '__nano_dt_tip') continue;
        allEls.push(el);
        if (el.shadowRoot) walk(el.shadowRoot, d + 1);
      }
    };
    walk(document, 0);
    const vis = el => {
      const r = el.getBoundingClientRect();
      return r.width > 1 && r.height > 1 && (el.offsetParent !== null || getComputedStyle(el).position === 'fixed');
    };
    const isInput = el => /^(INPUT|TEXTAREA|SELECT)$/.test(el.tagName) || el.isContentEditable;
    const isAct = el => /^(BUTTON|A)$/.test(el.tagName) || el.getAttribute('role') === 'button' || el.getAttribute('role') === 'tab';
    let nid = 1;
    const inputs = [], actions = [];
    for (const el of allEls) {
      if (!vis(el)) continue;
      if (isInput(el) && inputs.length < 35) {
        const id = nid++; el.setAttribute('data-nano-id', String(id));
        const r = el.getBoundingClientRect(), t = (el.type || el.tagName || 'text').toLowerCase();
        inputs.push({
          id, selector: '[data-nano-id="' + id + '"]', tag: el.tagName.toLowerCase(), type: t,
          name: el.name || el.id || '', protected: t === 'password',
          label: (el.placeholder || el.getAttribute('aria-label') || el.name || '').slice(0, 60),
          rect: [Math.round(r.left), Math.round(r.top), Math.round(r.width), Math.round(r.height)]
        });
      } else if (isAct(el) && actions.length < 45) {
        const txt = ((el.innerText || el.value || el.getAttribute('aria-label') || el.title || '') + '').replace(/\s+/g, ' ').trim();
        if (!txt) continue;
        const id = nid++; el.setAttribute('data-nano-id', String(id));
        const r = el.getBoundingClientRect();
        actions.push({
          id, selector: '[data-nano-id="' + id + '"]', tag: el.tagName.toLowerCase(),
          href: el.getAttribute('href') || undefined, text: txt.slice(0, 75),
          rect: [Math.round(r.left), Math.round(r.top), Math.round(r.width), Math.round(r.height)]
        });
      }
    }
    const headings = Array.from(document.querySelectorAll('h1,h2,h3')).filter(vis).slice(0, 10)
      .map(h => h.innerText.replace(/\s+/g, ' ').trim().slice(0, 90)).filter(Boolean);
    return JSON.stringify({ title: document.title || '', url: location.href || '', headings, inputs, actions });
  } catch (e) { return JSON.stringify({ error: String(e) }); }
})();
''';

  /// Extrae datos estructurados JSON: meta, encabezados, tablas, formularios, enlaces y medios.
  static const String extractStructuredScript = r'''
(function() {
  try {
    const tables = Array.from(document.querySelectorAll('table')).slice(0, 8).map(t => {
      const rows = Array.from(t.querySelectorAll('tr')).slice(0, 25).map(tr =>
        Array.from(tr.querySelectorAll('th,td')).map(c => (c.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 120))
      ).filter(r => r.some(Boolean));
      return { rowsCount: rows.length, rows };
    }).filter(t => t.rowsCount > 0);
    const forms = Array.from(document.querySelectorAll('form')).slice(0, 10).map(f => ({
      id: f.id || '', action: f.getAttribute('action') || '', method: (f.method || 'GET').toUpperCase(),
      fields: Array.from(f.querySelectorAll('input,select,textarea')).slice(0, 15).map(el => ({
        name: el.name || el.id || '', type: el.type || el.tagName.toLowerCase(),
        placeholder: (el.placeholder || el.getAttribute('aria-label') || '').slice(0, 50)
      }))
    }));
    const links = Array.from(document.querySelectorAll('a[href]')).slice(0, 40).map(a => ({
      text: (a.innerText || a.getAttribute('aria-label') || '').replace(/\s+/g, ' ').trim().slice(0, 70),
      href: a.href
    })).filter(l => l.text && /^https?:/i.test(l.href));
    const media = Array.from(document.querySelectorAll('video,audio')).slice(0, 10).map(m => ({
      tag: m.tagName.toLowerCase(), paused: !!m.paused, duration: Number.isFinite(m.duration) ? Math.round(m.duration) : null,
      src: (m.currentSrc || m.src || '').slice(0, 180)
    }));
    const metaDesc = document.querySelector('meta[name="description"]')?.content || '';
    return JSON.stringify({
      title: document.title || '', url: location.href || '', description: metaDesc.slice(0, 260),
      tables, forms, linksCount: links.length, links: links.slice(0, 25), media
    });
  } catch (e) { return JSON.stringify({ error: String(e) }); }
})();
''';

  /// Simula eventos reales de hover (`pointerover`, `mouseover`, `mouseenter`) en DOM o Shadow DOM.
  static String buildHoverScript({required String selector}) => '''
(function() {
  try {
    $deepFinderJs
    const s = ${jsonEncode(selector)}, el = __nanoFind(s);
    if (!el) return JSON.stringify({ ok: false, reason: 'Elemento no encontrado: ' + s });
    el.scrollIntoView({ block: 'center', behavior: 'instant' });
    const r = el.getBoundingClientRect(), opts = { bubbles: true, cancelable: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 };
    for (const ev of ['pointerover', 'pointerenter', 'mouseover', 'mouseenter', 'mousemove']) {
      el.dispatchEvent(new MouseEvent(ev, opts));
    }
    return JSON.stringify({ ok: true, tag: el.tagName.toLowerCase(), text: (el.innerText || '').trim().slice(0, 60) });
  } catch (e) { return JSON.stringify({ ok: false, reason: String(e) }); }
})();
''';

  /// Despacha pulsación de tecla real (`Enter`, `Escape`, `Tab`, `ArrowDown`, etc.) sobre foco o selector.
  static String buildPressKeyScript({
    required String key,
    String? selector,
    bool ctrl = false,
    bool shift = false,
    bool alt = false,
  }) => '''
(function() {
  try {
    $deepFinderJs
    const k = ${jsonEncode(key)}, sel = ${jsonEncode(selector ?? '')};
    const el = (sel ? __nanoFind(sel) : null) || document.activeElement || document.body;
    if (!el) return JSON.stringify({ ok: false, reason: 'Sin nodo activo' });
    if (el.focus) el.focus();
    const opts = { key: k, code: k.length === 1 ? 'Key' + k.toUpperCase() : k, bubbles: true, cancelable: true,
      ctrlKey: ${ctrl ? 'true' : 'false'}, shiftKey: ${shift ? 'true' : 'false'}, altKey: ${alt ? 'true' : 'false'} };
    el.dispatchEvent(new KeyboardEvent('keydown', opts));
    el.dispatchEvent(new KeyboardEvent('keypress', opts));
    el.dispatchEvent(new KeyboardEvent('keyup', opts));
    if (k === 'Enter' && el.form && !/comprar|pagar|checkout|buy|order/i.test(el.form.innerText || '')) el.form.requestSubmit();
    return JSON.stringify({ ok: true, key: k, target: el.tagName.toLowerCase() });
  } catch (e) { return JSON.stringify({ ok: false, reason: String(e) }); }
})();
''';

  /// Evalúa una expresión JS controlada dentro de una IIFE asíncrona sin romper el contexto de página.
  static String buildSafeEvalScript({required String code}) {
    final safe = jsonEncode(code);
    return '''
(async function() {
  try {
    const fn = new Function('return (async () => { return (' + $safe + '); })()');
    let out; try { out = await fn(); } catch (_) { out = (0, eval)($safe); }
    return JSON.stringify({ ok: true, value: typeof out === 'object' && out !== null ? out : String(out) });
  } catch (e) { return JSON.stringify({ ok: false, error: String(e) }); }
})();
''';
  }
}
