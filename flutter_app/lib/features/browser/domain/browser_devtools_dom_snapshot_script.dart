// browser_devtools_dom_snapshot_script.dart — Script extractor de DOM, Storage y Stack PC7.
// QUÉ HACE: Recorre el árbol DOM vivo (omitiendo el overlay propio de Nano), lee `localStorage`,
//   `sessionStorage`, Service Workers, `CacheStorage` y detecta librerías reales en la página.
// CÓMO FUNCIONA: Se ejecuta bajo demanda vía `callAsyncJavaScript` devolviendo JSON acotado.
// POR QUÉ EXISTE: Mantiene `browser_service_inspector_script.dart` bajo 199 líneas (SRP).
library;

abstract final class BrowserDevToolsDomSnapshotScript {
  /// Script asíncrono que recolecta el estado estructural vivo del documento actual.
  static const String source = r'''
(async function() {
  try {
    const dt = window.__nanoDevTools || { reqs: [], logs: [] };
    const sw = [], cachesList = [], libs = new Set(), domNodes = [];
    if (navigator.serviceWorker?.getRegistrations) {
      try {
        for (const r of await navigator.serviceWorker.getRegistrations()) {
          const s = r.active || r.waiting || r.installing;
          const st = r.active ? 'active' : (r.waiting ? 'waiting' : 'installing');
          sw.push('[' + st + '] ' + (r.scope || '') + (s?.scriptURL ? ' -> ' + s.scriptURL : ''));
        }
      } catch (_) {}
    }
    if (window.caches?.keys) {
      try { for (const k of (await caches.keys()).slice(0, 25)) cachesList.push(String(k)); } catch (_) {}
    }
    function readStore(st) {
      const out = {};
      try { for (let k = 0; k < st.length && k < 60; k++) { const key = st.key(k); out[key] = String(st.getItem(key) || '').slice(0, 320); } } catch (_) {}
      return out;
    }
    if (window.__NEXT_DATA__ || document.getElementById('__next')) libs.add('Next.js');
    if (window.React || document.querySelector('[data-reactroot],[data-reactid]')) libs.add('React');
    if (window.__VUE__ || document.querySelector('[data-v-app]')) libs.add('Vue.js');
    if (window.__NUXT__ || document.getElementById('__nuxt')) libs.add('Nuxt');
    if (window.ng || document.querySelector('[ng-version]')) libs.add('Angular');
    if (window.__svelte) libs.add('Svelte');
    if (window.THREE) libs.add('Three.js');
    if (window.jQuery || window.$?.fn?.jquery) libs.add('jQuery');
    for (const sc of Array.from(document.scripts || []).slice(0, 40)) {
      const src = (sc.src || '').toLowerCase();
      if (src.includes('tailwind')) libs.add('Tailwind CSS');
      if (src.includes('firebase')) libs.add('Firebase');
      if (src.includes('supabase')) libs.add('Supabase');
      if (src.includes('stripe')) libs.add('Stripe');
      if (src.includes('wp-content')) libs.add('WordPress');
      if (src.includes('@vite') || src.includes('/vite/')) libs.add('Vite');
    }
    function walk(el, depth, pathPrefix) {
      if (!el || domNodes.length >= 180 || depth > 7) return;
      if (el.id === '__nano_dt_box' || el.id === '__nano_dt_tip') return;
      const tag = el.tagName.toLowerCase();
      const sel = el.id ? ('#' + CSS.escape(el.id)) : pathPrefix;
      const attrs = Array.from(el.attributes || []).filter(a => a.name !== 'id' && a.name !== 'class').slice(0, 3).map(a => a.name + '="' + String(a.value).slice(0, 28) + '"').join(' ');
      let txt = '';
      for (const n of el.childNodes) if (n.nodeType === 3 && n.nodeValue.trim()) { txt = n.nodeValue.trim().slice(0, 60); break; }
      domNodes.push({ selector: sel, tag, depth, id: el.id || '', classes: typeof el.className === 'string' ? el.className.slice(0, 80) : '', attrs, text: txt, children: el.children.length });
      const counts = {}, seen = {};
      for (const c of Array.from(el.children)) { const ct = c.tagName.toLowerCase(); counts[ct] = (counts[ct] || 0) + 1; }
      for (const c of Array.from(el.children)) {
        const ct = c.tagName.toLowerCase(); seen[ct] = (seen[ct] || 0) + 1;
        const childSel = c.id ? ('#' + CSS.escape(c.id)) : (sel + ' > ' + ct + (counts[ct] > 1 ? ':nth-of-type(' + seen[ct] + ')' : ''));
        walk(c, depth + 1, childSel);
      }
    }
    if (document.documentElement) walk(document.documentElement, 0, 'html');
    const html = document.documentElement ? document.documentElement.outerHTML.slice(0, 45000) : '';
    return JSON.stringify({
      host: location.hostname || '', href: location.href || '', reqs: dt.reqs || [], logs: dt.logs || [],
      sw, caches: cachesList, libs: Array.from(libs), domNodes, html,
      domCount: document.querySelectorAll ? document.querySelectorAll('*').length : 0,
      cookies: String(document.cookie || ''), ls: readStore(window.localStorage), ss: readStore(window.sessionStorage)
    });
  } catch (_) { return '{}'; }
})();
''';
}
