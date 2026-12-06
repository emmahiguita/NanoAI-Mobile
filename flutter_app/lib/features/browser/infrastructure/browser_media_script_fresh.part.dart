// browser_media_script_fresh.part.dart — Cliente Innertube dual con intención Beats/Temas y 1 por artista.
//
// QUÉ HACE:
// Rompe la cámara de eco de 12 tarjetas de YouTube consultando en paralelo 2 semillas ortogonales
// en `/youtubei/v1/search` (`EgIQAQ==`) diferenciando automáticamente **Temas** vs **Beats**.
//
// CÓMO FUNCIONA:
// - Respeta `freshFilterMode` (`auto` / `songs` / `beats`): en `songs` excluye `type beat`/karaoke;
//   en `beats` prioriza instrumentales/productores nuevos 2026.
// - Impone máximo **1 pista por artista** incluyendo colaboraciones (`ft.` / `feat.` / `x` / `,`).
//
// POR QUÉ EXISTE:
// Garantiza música o beats 100 % puros, nuevos y variados sin mezclar formatos (< 199 líneas físicas).

part of 'browser_media_script.dart';

const String _mediaFreshScript = r'''
    const FRESH_KEY = '__nanoFreshPool_v2', QHIST_KEY = '__nanoQueryHist_v1', FILTER_KEY = '__nanoFreshFilter_v1';
    let freshPool = loadJson(FRESH_KEY, []);
    if (!Array.isArray(freshPool)) freshPool = [];
    const recentJsQueries = loadLocal(QHIST_KEY, []);
    let freshFilterMode = (() => {
      try {
        const m = localStorage.getItem(FILTER_KEY);
        return (m === 'songs' || m === 'beats' || m === 'auto') ? m : 'auto';
      } catch (_) { return 'auto'; }
    })();
    let freshInFlight = null, freshShelfLabel = 'Afinidad fresca', freshTimer = null;
    let lastVidId = '', lastVidSec = 0, lastVidDur = 0;

    const isYtWebHost = () => {
      const h = (location.hostname || '').toLowerCase();
      return h === 'm.youtube.com' || h === 'www.youtube.com' || h === 'youtube.com';
    };

    const runsTxt = n => n?.simpleText || (Array.isArray(n?.runs) ? n.runs.map(r => r.text || '').join('') : '');

    function getActiveIntent(curTitle) {
      if (freshFilterMode === 'beats' || freshFilterMode === 'songs') return freshFilterMode;
      return beatRe.test(curTitle || '') ? 'beats' : 'songs';
    }

    function setFreshFilterMode(mode) {
      if (mode !== 'auto' && mode !== 'songs' && mode !== 'beats') return freshFilterMode;
      freshFilterMode = mode;
      try { localStorage.setItem(FILTER_KEY, mode); } catch (_) {}
      fetchFreshMusicBatch(true);
      return freshFilterMode;
    }

    async function resolveDiscoverySeed(snap, altSlot = false, intent = 'songs') {
      if (!altSlot) {
        try {
          if (window.flutter_inappwebview?.callHandler) {
            const vid = document.querySelector('video');
            const curId = new URLSearchParams(location.search).get('v') || location.pathname;
            const curSec = vid && Number.isFinite(vid.currentTime) ? Math.round(vid.currentTime) : 0;
            const curDur = vid && Number.isFinite(vid.duration) ? Math.round(vid.duration) : 0;
            let fbSec = 0, fbDur = 0;
            if (lastVidId && lastVidId !== curId && lastVidDur >= 25) {
              fbSec = lastVidSec; fbDur = lastVidDur;
            }
            if (curId !== lastVidId) { lastVidId = curId; lastVidSec = curSec; lastVidDur = curDur; }
            else { lastVidSec = Math.max(lastVidSec, curSec); if (curDur > 0) lastVidDur = curDur; }
            const res = await Promise.race([
              window.flutter_inappwebview.callHandler('nanoMusicDiscoveryQuery', {
                title: snap.title, artist: snap.artist, tokens: snap.tokens,
                authors: snap.authors, intent, desktop: location.hostname.startsWith('www.'),
                playedSec: fbSec, durationSec: fbDur
              }),
              new Promise(r => setTimeout(() => r(null), 340))
            ]);
            if (res?.query) return { query: String(res.query).replace(/\bmix\b/gi, 'canciones'), label: String(res.label || 'Descubrimiento') };
          }
        } catch (_) {}
      }
      const angles = intent === 'beats'
        ? ['type beat 2026 instrumental', 'freestyle beat nuevo 2026', 'base instrumental rap 2026', 'dark melodic type beat prod', 'boom bap beat instrumental 2026']
        : ['estrenos canciones nuevas 2026', 'artistas similares tema oficial', 'hidden gems official audio', 'nuevos lanzamientos video oficial', 'live session estudio oficial'];
      const blocked = extractMusicTokens(snap.title || '');
      const tokPool = (snap.tokens || []).filter(t => !blocked.has(t));
      const authPool = (snap.authors || []).filter(a => a !== snap.artist);
      const seeds = intent === 'beats' ? [...tokPool, ...authPool] : (altSlot ? [...tokPool, ...authPool] : [...authPool, ...tokPool]);
      const base = seeds.length ? seeds[(altSlot ? Math.floor(seeds.length / 2) : 0) % seeds.length] : (snap.artist || 'musica');
      for (let i = 0; i < 6; i++) {
        const q = (base + ' ' + angles[(i + (altSlot ? 2 : 0)) % angles.length]).trim();
        if (!recentJsQueries.includes(q)) return { query: q, label: (intent === 'beats' ? 'Beats · ' : 'Temas · ') + base };
      }
      return { query: base + (intent === 'beats' ? ' type beat 2026' : ' estreno oficial 2026'), label: (intent === 'beats' ? 'Beats · ' : 'Temas · ') + base };
    }

    function parseInnertubeNodes(root, out) {
      if (!root || typeof root !== 'object') return;
      if (Array.isArray(root)) { for (const x of root) parseInnertubeNodes(x, out); return; }
      const v = root.videoWithContextRenderer || root.videoRenderer || root.compactVideoRenderer;
      if (v && v.videoId && !root.feedAdMetadataViewModel) out.push(v);
      for (const val of Object.values(root)) {
        if (val && typeof val === 'object') parseInnertubeNodes(val, out);
      }
    }

    function getYtContext() {
      try { const ctx = window.ytcfg?.get?.('INNERTUBE_CONTEXT'); if (ctx?.client) return ctx; } catch (_) {}
      const isDesk = location.hostname.startsWith('www.');
      return { client: { hl: 'es', gl: 'US', clientName: isDesk ? 'WEB' : 'MWEB', clientVersion: isDesk ? '2.20261125.01.00' : '2.20261125.00.00' } };
    }

    async function searchYtOnce(query) {
      const resp = await fetch('/youtubei/v1/search?prettyPrint=false', {
        method: 'POST', credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ context: getYtContext(), query, params: 'EgIQAQ==' })
      });
      if (!resp.ok) return [];
      const nodes = [];
      parseInnertubeNodes(await resp.json(), nodes);
      return nodes;
    }

    async function fetchFreshMusicBatch(forceNew = false) {
      if (!isYtWebHost()) return [];
      if (freshInFlight && !forceNew) return freshInFlight;
      const run = (async () => {
        try {
          const curId = extractVideoId(location.href);
          const snap = getTasteSnapshot();
          const intent = getActiveIntent(snap.title);
          const [seedA, seedB] = await Promise.all([
            resolveDiscoverySeed(snap, false, intent),
            resolveDiscoverySeed(snap, true, intent)
          ]);
          for (const q of [seedA.query, seedB.query]) {
            if (!recentJsQueries.includes(q)) recentJsQueries.push(q);
          }
          while (recentJsQueries.length > 32) recentJsQueries.shift();
          saveLocal(QHIST_KEY, recentJsQueries);
          freshShelfLabel = seedA.label;

          const [nodesA, nodesB] = await Promise.all([
            searchYtOnce(seedA.query),
            seedB.query !== seedA.query ? searchYtOnce(seedB.query) : Promise.resolve([])
          ]);
          const nodes = [];
          const maxLen = Math.max(nodesA.length, nodesB.length);
          for (let i = 0; i < maxLen; i++) {
            if (nodesA[i]) nodes.push(nodesA[i]);
            if (nodesB[i]) nodes.push(nodesB[i]);
          }

          const curAuthor = snap.artist || '';
          const curSig = songSignature(snap.title || '', curAuthor);
          const curSongTokens = extractMusicTokens(snap.title || '');
          const seenArtists = new Set(), seenSig = new Set([curSig]), seenIds = new Set();
          const batch = [];
          let ord = 0;
          for (const n of nodes) {
            const id = String(n.videoId || '');
            if (!id || id === curId || seenIds.has(id) || playedIds.has(id) || trackLedger[id]) continue;
            const title = runsTxt(n.headline || n.title).trim();
            const rawAuth = runsTxt(n.shortBylineText || n.ownerText || n.longBylineText).trim();
            const author = cleanAuthorName(rawAuth);
            const durTxt = runsTxt(n.lengthText) || runsTxt(n.thumbnailOverlays?.[0]?.thumbnailOverlayTimeStatusRenderer?.text);
            const durSec = parseSec(durTxt);
            if (!title || /\b(LIVE|EN VIVO|DIRECTO)\b/i.test(title + ' ' + durTxt)) continue;
            if (durSec > 0 && (durSec < 55 || durSec > 840)) continue;
            if (isBlacklisted(id, author || title) || noiseRe.test(normText(title))) continue;
            const isBeat = beatRe.test(title);
            if (intent === 'songs' && isBeat) continue;
            if (intent === 'beats' && !isBeat && !/\b(beat|prod|bpm|freestyle)\b/i.test(title + ' ' + rawAuth)) continue;
            const watched = (n.thumbnailOverlays || []).reduce((m, o) => Math.max(m, o?.thumbnailOverlayResumePlaybackRenderer?.percentDurationWatched || 0), 0);
            if (watched >= 35) continue;
            const sig = songSignature(title, author);
            const artists = extractArtistSet(title, author);
            let dupArtist = false;
            for (const a of artists) { if (seenArtists.has(a)) { dupArtist = true; break; } }
            if (dupArtist || (sig && seenSig.has(sig))) continue;
            seenIds.add(id);
            for (const a of artists) seenArtists.add(a);
            if (sig) seenSig.add(sig);
            const score = scoreMusicCandidate({
              id, rawText: title + ' ' + rawAuth, candTitle: title, candAuthor: author,
              order: ord++, durSec, progW: watched, curSongTokens, curAuthor,
              curFormats: new Set(), curIsNoise: false
            }) + (intent === 'beats' && isBeat ? 14 : 0);
            batch.push({ id, title, author: rawAuth.split(/[•·|\n]/)[0].trim() || author, authorKey: author || id, durTxt: durTxt || '', score, songSig: sig, intent, isHeard: false });
          }
          if (batch.length) {
            const keep = forceNew ? [] : freshPool.filter(x => (!x.intent || x.intent === intent) && !isBlacklisted(x.id, x.authorKey) && !playedIds.has(x.id) && !trackLedger[x.id] && !batch.some(b => b.id === x.id));
            freshPool = [...batch, ...keep].slice(0, 28);
            saveJson(FRESH_KEY, freshPool);
          }
          renderFreshMusicShelf();
          curateVisibleFeed();
          return freshPool;
        } catch (_) { return freshPool; }
        finally { freshInFlight = null; }
      })();
      freshInFlight = run;
      return run;
    }
  ''';
