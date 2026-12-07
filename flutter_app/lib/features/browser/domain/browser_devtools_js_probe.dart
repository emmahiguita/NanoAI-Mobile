// browser_devtools_js_probe.dart — Sonda JavaScript de red, medios y consola en tiempo real.
//
// QUÉ HACE:
// Intercepta en vivo `fetch`, `XMLHttpRequest`, `console.*` y errores globales JS, y ensambla
// [BrowserDevToolsMediaWsProbe] (WS/SSE/Media/Doc/JS/CSS) + [BrowserDevToolsDomPickerScript].
//
// CÓMO FUNCIONA:
// Se inyecta tanto en vivo al abrir DevTools como en `AT_DOCUMENT_START`, con cola de arranque
// (`flutterInAppWebViewPlatformReady`) hacia `callHandler('nanoDevToolsEvent', payload)`.
//
// POR QUÉ EXISTE:
// Captura cabeceras HTTP, payloads, previews de respuesta, WS/SSE y tiempos reales (< 199 líneas).
library;

import 'browser_devtools_dom_picker_script.dart';
import 'browser_devtools_media_ws_probe.dart';

/// Sonda JavaScript completa e idempotente para inspección web estilo DevTools.
abstract final class BrowserDevToolsJsProbe {
  static const String scriptGroup = 'nano_devtools_probe';

  /// Script `AT_DOCUMENT_START` idempotente con streaming de red, WS, SSE, Media, consola y DOM Picker.
  static const String interceptorScript =
      '$_networkAndConsoleProbe\n${BrowserDevToolsMediaWsProbe.source}\n${BrowserDevToolsDomPickerScript.source}\n})();';

  static const String _networkAndConsoleProbe = r'''
(() => {
  if (window.__nanoDevTools) { window.__nanoDevTools.setActive?.(true); return; }
  const navT0 = performance?.timeOrigin ? performance.now() : Date.now();
  const nowOff = () => Math.max(0, Math.round((performance?.now ? performance.now() : Date.now()) - navT0));
  const reqs = [], logs = [], queue = [], seenPerf = new Set();
  let seq = 0, probeActive = true, perfObs = null;

  function emit(ev) {
    if (!probeActive) return;
    try {
      if (window.flutter_inappwebview?.callHandler) {
        while (queue.length) window.flutter_inappwebview.callHandler('nanoDevToolsEvent', queue.shift());
        window.flutter_inappwebview.callHandler('nanoDevToolsEvent', ev);
      } else if (queue.length < 200) { queue.push(ev); }
    } catch (_) {}
  }
  function setProbeActive(on) {
    probeActive = !!on;
    if (!probeActive) {
      queue.length = 0;
      try { perfObs?.disconnect(); } catch (_) {}
      window.__nanoDevTools?.setPicker?.(false);
    } else if (perfObs) {
      try { perfObs.observe({ type: 'resource', buffered: false }); } catch (_) {}
    }
    return probeActive;
  }
  window.addEventListener('flutterInAppWebViewPlatformReady', () => emit({ type: 'ready' }), { once: true });

  const absUrl = u => { try { return new URL(String(u || ''), location.href).href; } catch (_) { return String(u || ''); } };
  const clip = (s, n) => s == null ? '' : String(s).slice(0, n);
  const hdrObj = h => {
    const o = {};
    try {
      if (!h) return o;
      if (typeof h.forEach === 'function') h.forEach((v, k) => { o[String(k)] = clip(v, 500); });
      else if (Array.isArray(h)) h.forEach(p => { if (p && p.length >= 2) o[String(p[0])] = clip(p[1], 500); });
      else if (typeof h === 'object') Object.keys(h).forEach(k => { o[k] = clip(h[k], 500); });
    } catch (_) {}
    return o;
  };
  // Identifica tipos textuales seguros para previsualizar cuerpo sin bloquear streams SSE.
  const isTextMime = m => /json|text|xml|javascript|html|graphql|urlencoded/i.test(m || '') && !/event-stream/i.test(m || '');
  const pushReq = r => { if (reqs.length >= 160) reqs.shift(); reqs.push(r); };
  const pushLog = (lvl, msg, src) => {
    const text = clip(msg, 800), source = clip(src || '', 160);
    if (logs.length >= 140) logs.shift();
    logs.push('[' + lvl + '] ' + text);
    emit({ type: 'console', level: lvl, message: text, source, ts: Date.now() });
  };

  const origFetch = window.fetch;
  if (typeof origFetch === 'function') {
    window.fetch = async function(...args) {
      const id = 'f_' + (++seq), t0 = Date.now(), startOff = nowOff();
      const input = args[0], init = args[1] || {};
      const url = absUrl(typeof input === 'string' ? input : (input?.url || input));
      const method = String(init.method || input?.method || 'GET').toUpperCase();
      const reqHeaders = Object.assign(hdrObj(input?.headers), hdrObj(init.headers));
      const reqBody = typeof init.body === 'string' ? clip(init.body, 3000) : (init.body ? '[' + (init.body.constructor?.name || 'Body') + ']' : '');
      const initiator = /googlevideo\.com\/videoplayback|mime=(video|audio)/i.test(url) ? 'media' : 'fetch';
      emit({ type: 'req_start', id, url, initiator, method, startOff, reqHeaders, reqBody });
      try {
        const res = await origFetch.apply(this, args);
        const resHeaders = hdrObj(res.headers), mime = resHeaders['content-type'] || '';
        const cl = parseInt(resHeaders['content-length'] || '0', 10) || 0;
        const done = { id, url, initiator, method, status: res.status || 200, mime, duration: Date.now() - t0, size: cl, reqHeaders, resHeaders, reqBody, preview: '' };
        pushReq(done); emit(Object.assign({ type: 'req_end' }, done));
        if (res.type !== 'opaque' && isTextMime(mime) && cl <= 262144) {
          try {
            res.clone().text().then(txt => {
              done.size = done.size || txt.length;
              done.preview = clip(txt, 6000);
              emit(Object.assign({ type: 'req_end' }, done));
            }).catch(() => {});
          } catch (_) {}
        }
        return res;
      } catch (e) {
        const fail = { id, url, initiator, method, status: 599, duration: Date.now() - t0, size: 0, reqHeaders, reqBody, preview: clip(e?.message || e, 600) };
        pushReq(fail); emit(Object.assign({ type: 'req_end' }, fail)); throw e;
      }
    };
  }

  const XP = XMLHttpRequest.prototype, oOpen = XP.open, oHdr = XP.setRequestHeader, oSend = XP.send;
  XP.open = function(m, u) { this.__nId = 'x_' + (++seq); this.__nM = String(m || 'GET').toUpperCase(); this.__nU = absUrl(u); this.__nH = {}; return oOpen.apply(this, arguments); };
  XP.setRequestHeader = function(k, v) { try { if (this.__nH) this.__nH[String(k)] = clip(v, 500); } catch (_) {} return oHdr.apply(this, arguments); };
  XP.send = function(body) {
    const t0 = Date.now(), id = this.__nId || ('x_' + (++seq)), url = this.__nU || '', method = this.__nM || 'GET';
    const reqBody = typeof body === 'string' ? clip(body, 3000) : (body ? '[Payload binario/FormData]' : '');
    const initiator = /googlevideo\.com\/videoplayback|mime=(video|audio)/i.test(url) ? 'media' : 'xmlhttprequest';
    emit({ type: 'req_start', id, url, initiator, method, startOff: nowOff(), reqHeaders: this.__nH || {}, reqBody });
    this.addEventListener('loadend', () => {
      const resHeaders = {};
      try { (this.getAllResponseHeaders() || '').trim().split(/[\r\n]+/).forEach(l => { const idx = l.indexOf(':'); if (idx > 0) resHeaders[l.slice(0, idx).trim().toLowerCase()] = clip(l.slice(idx + 1).trim(), 500); }); } catch (_) {}
      const mime = resHeaders['content-type'] || '';
      let preview = '', size = parseInt(resHeaders['content-length'] || '0', 10) || 0;
      try { if ((!this.responseType || this.responseType === 'text') && typeof this.responseText === 'string') { size = size || this.responseText.length; preview = clip(this.responseText, 6000); } else if (this.responseType === 'json' && this.response) { preview = clip(JSON.stringify(this.response, null, 2), 6000); size = size || preview.length; } } catch (_) {}
      const done = { id, url, initiator, method, status: this.status || 0, mime, duration: Date.now() - t0, size, reqHeaders: this.__nH || {}, resHeaders, reqBody, preview };
      pushReq(done); emit(Object.assign({ type: 'req_end' }, done));
    }, { once: true });
    return oSend.apply(this, arguments);
  };

  for (const lvl of ['log', 'info', 'warn', 'error', 'debug']) {
    const orig = console[lvl];
    if (typeof orig === 'function') {
      console[lvl] = function(...a) {
        try { pushLog(lvl.toUpperCase(), a.map(x => { try { return typeof x === 'object' ? JSON.stringify(x) : String(x); } catch (_) { return String(x); } }).join(' ')); } catch (_) {}
        return orig.apply(this, a);
      };
    }
  }
  window.addEventListener('error', e => pushLog('ERROR', e.message || 'Runtime error', (e.filename || '') + (e.lineno ? ':' + e.lineno : '')));
  window.addEventListener('unhandledrejection', e => pushLog('ERROR', 'Unhandled Promise: ' + String(e.reason?.message || e.reason || 'rejected')));
''';
}
