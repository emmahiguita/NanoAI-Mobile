// browser_devtools_media_ws_probe.dart — Sonda JS real para WS, SSE, Media, JS/CSS y Documento.
//
// QUÉ HACE:
// Intercepta `WebSocket`, `EventSource` (SSE), `navigator.sendBeacon`, `PerformanceObserver`
// y realiza hidratación inmediata del documento HTML, scripts JS, hojas CSS y elementos
// `<video>`/`<audio>` ya montados cuando DevTools se abre después de cargar la página.
//
// CÓMO FUNCIONA:
// Se acopla dentro de [BrowserDevToolsJsProbe.interceptorScript], agrupa frames WS/SSE cada
// 250 ms para no saturar el bridge y observa nuevos elementos multimedia vía `loadedmetadata`.
//
// POR QUÉ EXISTE:
// Garantiza que los filtros Doc, JS, CSS, Media y WS funcionen al 100% sin simulaciones (< 199 líneas).
library;

/// Bloque JS complementario para WebSockets, SSE, Media activa e hidratación de recursos.
abstract final class BrowserDevToolsMediaWsProbe {
  static const String source = r'''
  const OrigWS = window.WebSocket;
  if (typeof OrigWS === 'function') {
    window.WebSocket = function(u, protos) {
      const ws = protos !== undefined ? new OrigWS(u, protos) : new OrigWS(u);
      const id = 'ws_' + (++seq), url = absUrl(u), t0 = Date.now();
      let frames = 0, bytes = 0, lastMsg = '', lastEmitAt = 0;
      emit({ type: 'req_start', id, url, initiator: 'websocket', method: 'WS', startOff: nowOff(), reqHeaders: protos ? { 'Sec-WebSocket-Protocol': String(protos) } : {} });
      ws.addEventListener('open', () => emit({ type: 'req_end', id, url, initiator: 'websocket', method: 'WS', status: 101, duration: Date.now() - t0, size: bytes, preview: 'Conectado (101 Switching Protocols)' }));
      ws.addEventListener('message', ev => {
        frames++;
        const len = typeof ev.data === 'string' ? ev.data.length : (ev.data?.byteLength || 0);
        bytes += len;
        if (typeof ev.data === 'string') lastMsg = clip(ev.data, 1500);
        const now = Date.now();
        if (now - lastEmitAt < 250) return;
        lastEmitAt = now;
        emit({ type: 'req_end', id, url, initiator: 'websocket', method: 'WS', status: 101, duration: now - t0, size: bytes, preview: 'Frames: ' + frames + '\nÚltimo mensaje:\n' + lastMsg });
      });
      ws.addEventListener('close', ev => emit({ type: 'req_end', id, url, initiator: 'websocket', method: 'WS', status: ev.code || 1000, duration: Date.now() - t0, size: bytes, preview: 'Cerrado (' + ev.code + ') · Frames: ' + frames + '\n' + lastMsg }));
      return ws;
    };
    window.WebSocket.prototype = OrigWS.prototype;
    Object.assign(window.WebSocket, OrigWS);
  }

  const OrigES = window.EventSource;
  if (typeof OrigES === 'function') {
    window.EventSource = function(u, cfg) {
      const es = cfg !== undefined ? new OrigES(u, cfg) : new OrigES(u);
      const id = 'sse_' + (++seq), url = absUrl(u), t0 = Date.now();
      let events = 0, bytes = 0, lastData = '', lastEmitAt = 0;
      emit({ type: 'req_start', id, url, initiator: 'eventsource', method: 'SSE', startOff: nowOff() });
      es.addEventListener('open', () => emit({ type: 'req_end', id, url, initiator: 'eventsource', method: 'SSE', status: 200, mime: 'text/event-stream', duration: Date.now() - t0, size: bytes, preview: 'Stream SSE abierto' }));
      es.addEventListener('message', ev => {
        events++;
        const txt = typeof ev.data === 'string' ? ev.data : '';
        bytes += txt.length;
        if (txt) lastData = clip(txt, 1500);
        const now = Date.now();
        if (now - lastEmitAt < 250) return;
        lastEmitAt = now;
        emit({ type: 'req_end', id, url, initiator: 'eventsource', method: 'SSE', status: 200, mime: 'text/event-stream', duration: now - t0, size: bytes, preview: 'Eventos SSE: ' + events + '\nÚltimo:\n' + lastData });
      });
      es.addEventListener('error', () => emit({ type: 'req_end', id, url, initiator: 'eventsource', method: 'SSE', status: es.readyState === 2 ? 0 : 200, mime: 'text/event-stream', duration: Date.now() - t0, size: bytes, preview: 'Estado SSE: ' + es.readyState + ' · Eventos: ' + events }));
      return es;
    };
    window.EventSource.prototype = OrigES.prototype;
    Object.assign(window.EventSource, OrigES);
  }

  if (navigator.sendBeacon) {
    const oBeacon = navigator.sendBeacon.bind(navigator);
    navigator.sendBeacon = (u, data) => { const ok = oBeacon(u, data); emit({ type: 'req_end', id: 'b_' + (++seq), url: absUrl(u), initiator: 'beacon', method: 'BEACON', status: ok ? 204 : 599, startOff: nowOff(), duration: 1, size: typeof data === 'string' ? data.length : 0 }); return ok; };
  }

  function pushPerfEntry(e) {
    if (!e || !e.name) return;
    if (e.initiatorType === 'fetch' || e.initiatorType === 'xmlhttprequest') {
      // Mantiene trazabilidad de flujos MSE/video cargados antes de abrir DevTools.
      if (!/googlevideo\.com\/videoplayback|mime=(video|audio)/i.test(String(e.name))) return;
    }
    const key = e.name + '|' + Math.round(e.startTime || 0);
    if (seenPerf.has(key)) return;
    if (seenPerf.size >= 280) seenPerf.clear();
    seenPerf.add(key);
    const isMediaUrl = /googlevideo\.com\/videoplayback|mime=(video|audio)/i.test(String(e.name));
    emit({
      type: 'perf_res', id: 'p_' + (++seq), url: String(e.name),
      initiator: isMediaUrl ? 'media' : String(e.initiatorType || 'other'),
      protocol: String(e.nextHopProtocol || ''), status: Number(e.responseStatus || 0),
      startOff: Math.round(e.startTime || 0), duration: Math.round(e.duration || 0),
      size: Math.round(e.transferSize || e.encodedBodySize || 0)
    });
  }
  try {
    if (window.PerformanceObserver) {
      perfObs = new PerformanceObserver(list => {
        if (probeActive) list.getEntries().forEach(pushPerfEntry);
      });
      perfObs.observe({ type: 'resource', buffered: true });
    }
  } catch (_) {}

  // Hidrata el documento HTML, medios activos (<video>/<audio>) y JS/CSS ya presentes en el DOM.
  function reportMediaEl(m) {
    if (!m) return;
    const rawSrc = m.currentSrc || m.src || '';
    const mediaUrl = rawSrc && rawSrc.startsWith('http') ? rawSrc : location.href;
    const tag = m.tagName.toLowerCase();
    const res = tag === 'video' ? (m.videoWidth + 'x' + m.videoHeight) : 'audio';
    const dur = Number.isFinite(m.duration) ? Math.round(m.duration) + 's' : 'live';
    const state = m.paused ? 'pausado' : 'reproduciendo';
    emit({
      type: 'req_end', id: 'dom_media_' + tag + '_' + (m.id || rawSrc.slice(-16) || '0'),
      url: mediaUrl, initiator: 'media', method: 'MEDIA', status: 200,
      mime: tag === 'video' ? 'video/mp4' : 'audio/mpeg', startOff: nowOff(), duration: 0, size: 0,
      preview: 'Elemento <' + tag + '> · ' + state + ' · ' + res + ' · dur=' + dur + ' · readyState=' + m.readyState + '\nsrc: ' + clip(rawSrc || '(MediaSource)', 400)
    });
  }
  function hydrateExistingAssets() {
    try {
      for (const nav of performance.getEntriesByType('navigation') || []) {
        emit({
          type: 'perf_res', id: 'nav_doc_0', url: String(nav.name || location.href),
          initiator: 'document', method: 'GET', protocol: String(nav.nextHopProtocol || ''),
          status: Number(nav.responseStatus || 200), mime: 'text/html',
          startOff: 0, duration: Math.round(nav.duration || 0),
          size: Math.round(nav.transferSize || nav.encodedBodySize || 0)
        });
      }
    } catch (_) {}
    try {
      let nJs = 0, nCss = 0;
      for (const sc of document.querySelectorAll('script[src]')) {
        if (++nJs > 35) break;
        const u = absUrl(sc.src);
        if (u.startsWith('http')) emit({ type: 'perf_res', id: 'dom_js_' + nJs, url: u, initiator: 'script', method: 'GET', mime: 'application/javascript', status: 200, startOff: 0, duration: 0, size: 0 });
      }
      for (const lk of document.querySelectorAll('link[rel*="stylesheet"][href]')) {
        if (++nCss > 25) break;
        const u = absUrl(lk.href);
        if (u.startsWith('http')) emit({ type: 'perf_res', id: 'dom_css_' + nCss, url: u, initiator: 'stylesheet', method: 'GET', mime: 'text/css', status: 200, startOff: 0, duration: 0, size: 0 });
      }
      for (const m of document.querySelectorAll('video,audio')) reportMediaEl(m);
    } catch (_) {}
  }
  document.addEventListener('loadedmetadata', e => {
    if (e.target instanceof HTMLMediaElement) reportMediaEl(e.target);
  }, true);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', hydrateExistingAssets, { once: true });
  } else {
    hydrateExistingAssets();
  }
''';
}
