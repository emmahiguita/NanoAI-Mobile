// browser_devtools_dom_picker_script.dart — Selector visual e inspector DOM/CSS en vivo.
//
// QUÉ HACE:
// Dibuja el overlay interactivo de selección estilo Chrome DevTools (`#__nano_dt_box` y
// `#__nano_dt_tip`), calcula selectores CSS/XPath únicos, Box Model y `getComputedStyle`.
//
// CÓMO FUNCIONA:
// Se acopla a `window.__nanoDevTools` para resaltar nodos al tocar la página o desde el árbol.
//
// POR QUÉ EXISTE:
// Separa la inspección visual de elementos de la intercepción de red por SRP (< 199 líneas).
library;

abstract final class BrowserDevToolsDomPickerScript {
  /// Bloque JS que añade `inspectEl`, `setPicker` y `highlight` a `window.__nanoDevTools`.
  static const String source = r'''
  let pickerOn = false, boxEl = null, tipEl = null, suppressClickUntil = 0;
  let touchListenersAttached = false, clickTimer = null;
  function cssPath(el) {
    if (!el || el.nodeType !== 1) return '';
    if (el.id) return '#' + CSS.escape(el.id);
    const parts = [];
    let cur = el;
    while (cur && cur.nodeType === 1 && parts.length < 5 && cur !== document.documentElement) {
      let p = cur.tagName.toLowerCase();
      if (cur.id) { parts.unshift('#' + CSS.escape(cur.id)); break; }
      const parent = cur.parentElement;
      if (parent) {
        const sibs = Array.from(parent.children).filter(c => c.tagName === cur.tagName);
        if (sibs.length > 1) p += ':nth-of-type(' + (sibs.indexOf(cur) + 1) + ')';
      }
      parts.unshift(p); cur = parent;
    }
    return parts.join(' > ');
  }
  function xpathOf(el) {
    const segs = [];
    for (let n = el; n && n.nodeType === 1; n = n.parentNode) {
      let i = 1;
      for (let s = n.previousSibling; s; s = s.previousSibling) {
        if (s.nodeType === 1 && s.tagName === n.tagName) i++;
      }
      segs.unshift(n.tagName.toLowerCase() + '[' + i + ']');
    }
    return '/' + segs.join('/');
  }
  function ensureOverlay() {
    if (!boxEl && document.body) {
      boxEl = document.createElement('div'); boxEl.id = '__nano_dt_box';
      boxEl.style.cssText = 'position:fixed;pointer-events:none;z-index:2147483646;border:2px solid #38BDF8;background:rgba(56,189,248,0.16);border-radius:3px;display:none;transition:all 50ms ease-out;';
      tipEl = document.createElement('div'); tipEl.id = '__nano_dt_tip';
      tipEl.style.cssText = 'position:fixed;pointer-events:none;z-index:2147483647;background:#0F172A;color:#F8FAFC;font:600 11px monospace;padding:3px 7px;border-radius:4px;border:1px solid #38BDF8;display:none;white-space:nowrap;';
      document.body.append(boxEl, tipEl);
    }
  }
  function drawHighlight(el) {
    if (!el || el.id === '__nano_dt_box' || el.id === '__nano_dt_tip') return;
    ensureOverlay(); if (!boxEl) return;
    const r = el.getBoundingClientRect();
    boxEl.style.display = 'block'; boxEl.style.left = r.left + 'px'; boxEl.style.top = r.top + 'px';
    boxEl.style.width = Math.max(2, r.width) + 'px'; boxEl.style.height = Math.max(2, r.height) + 'px';
    tipEl.style.display = 'block';
    tipEl.style.left = Math.max(4, Math.min(window.innerWidth - 180, r.left)) + 'px';
    tipEl.style.top = (r.top > 28 ? r.top - 24 : r.bottom + 4) + 'px';
    tipEl.textContent = el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') + ' · ' + Math.round(r.width) + '×' + Math.round(r.height);
  }
  function hideHighlight() { if (boxEl) boxEl.style.display = 'none'; if (tipEl) tipEl.style.display = 'none'; }
  function inspectEl(el) {
    if (!el || el.nodeType !== 1) return null;
    const r = el.getBoundingClientRect(), cs = getComputedStyle(el), attrs = {}, styles = {};
    for (const a of Array.from(el.attributes || []).slice(0, 24)) attrs[a.name] = clip(a.value, 240);
    for (const k of ['display','position','width','height','color','background-color','font-family','font-size','font-weight','line-height','padding','margin','border','border-radius','flex','gap','z-index','opacity','overflow']) {
      const v = cs.getPropertyValue(k); if (v) styles[k] = v;
    }
    return {
      selector: cssPath(el), xpath: xpathOf(el), tag: el.tagName.toLowerCase(), id: el.id || '',
      classes: typeof el.className === 'string' ? clip(el.className, 160) : '',
      width: Math.round(r.width), height: Math.round(r.height), top: Math.round(r.top), left: Math.round(r.left),
      margin: cs.margin || '0px', border: cs.borderWidth || '0px', padding: cs.padding || '0px',
      attributes: attrs, styles, innerText: clip(el.innerText || '', 600), outerHtml: clip(el.outerHTML || '', 4000)
    };
  }
  const ptOf = e => e.changedTouches?.[0] || e.touches?.[0] || e;
  const pickTarget = e => {
    const pt = ptOf(e);
    return document.elementFromPoint(pt.clientX ?? 0, pt.clientY ?? 0) || e.target;
  };
  const onMove = e => {
    if (!pickerOn) return;
    if (e.cancelable) e.preventDefault();
    const t = pickTarget(e);
    if (t) drawHighlight(t);
  };
  const onDown = e => {
    if (!pickerOn) return;
    e.preventDefault(); e.stopImmediatePropagation();
    const t = pickTarget(e);
    if (t) drawHighlight(t);
  };
  const onSuppressClick = e => {
    if (Date.now() <= suppressClickUntil) { e.preventDefault(); e.stopImmediatePropagation(); }
    detachClickSuppressor();
  };
  function detachClickSuppressor() {
    if (clickTimer) { clearTimeout(clickTimer); clickTimer = null; }
    document.removeEventListener('click', onSuppressClick, true);
  }
  function attachTouchListeners() {
    if (touchListenersAttached) return;
    touchListenersAttached = true;
    document.addEventListener('pointerdown', onDown, true);
    document.addEventListener('pointermove', onMove, { capture: true, passive: false });
    document.addEventListener('touchstart', onDown, { capture: true, passive: false });
    document.addEventListener('touchmove', onMove, { capture: true, passive: false });
    document.addEventListener('touchend', finalizePick, { capture: true, passive: false });
    document.addEventListener('click', finalizePick, true);
  }
  function detachTouchListeners() {
    if (!touchListenersAttached) return;
    touchListenersAttached = false;
    document.removeEventListener('pointerdown', onDown, true);
    document.removeEventListener('pointermove', onMove, { capture: true, passive: false });
    document.removeEventListener('touchstart', onDown, { capture: true, passive: false });
    document.removeEventListener('touchmove', onMove, { capture: true, passive: false });
    document.removeEventListener('touchend', finalizePick, { capture: true, passive: false });
    document.removeEventListener('click', finalizePick, true);
  }
  const finalizePick = e => {
    if (!pickerOn) return;
    e.preventDefault(); e.stopImmediatePropagation();
    suppressClickUntil = Date.now() + 450;
    const t = pickTarget(e);
    drawHighlight(t);
    const info = inspectEl(t);
    pickerOn = false;
    detachTouchListeners();
    document.addEventListener('click', onSuppressClick, true);
    clickTimer = setTimeout(detachClickSuppressor, 450);
    setTimeout(hideHighlight, 1400);
    if (info) emit({ type: 'element_picked', element: info });
  };
  window.__nanoDevTools = {
    reqs, logs, pushLog, inspectEl,
    setPicker: on => {
      pickerOn = !!on;
      if (pickerOn) { detachClickSuppressor(); attachTouchListeners(); }
      else { detachTouchListeners(); detachClickSuppressor(); hideHighlight(); }
      return pickerOn;
    },
    setActive: setProbeActive,
    highlight: sel => {
      try {
        const el = document.querySelector(sel); if (!el) return null;
        el.scrollIntoView({ block: 'center', behavior: 'smooth' });
        drawHighlight(el); setTimeout(hideHighlight, 1800);
        return inspectEl(el);
      } catch (_) { return null; }
    }
  };
''';
}
