// browser_media_script_fresh.part.dart — Cliente Innertube dual con intención Beats/Temas y 1 por artista.
//
// QUÉ HACE:
// Rompe la cámara de eco de 12 tarjetas de YouTube consultando en paralelo 2 semillas ortogonales
// en `/youtubei/v1/search` (`EgIQAQ==`) diferenciando automáticamente **Temas** vs **Beats**.
//
// CÓMO FUNCIONA:
// - Respeta `freshFilterMode` (`auto` / `songs` / `beats`): en `songs` excluye `type beat`/karaoke;
//   en `beats` prioriza instrumentales y suma bono a la familia tropical/caribeña (`tropicalRe`).
// - Las semillas viven en `browser_media_script_seed.part.dart`.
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
        return (m === 'songs' || m === 'beats' || m === 'tropical' || m === 'auto') ? m : 'auto';
      } catch (_) { return 'auto'; }
    })();
    let freshInFlight = null, freshShelfLabel = 'Afinidad fresca', freshTimer = null, lastFreshFetchAt = 0;
    const isYtWebHost = () => {
      const h = (location.hostname || '').toLowerCase();
      return h === 'm.youtube.com' || h === 'www.youtube.com' || h === 'youtube.com';
    };
    const runsTxt = n => n?.simpleText || (Array.isArray(n?.runs) ? n.runs.map(r => r.text || '').join('') : '');
    function getActiveIntent(curTitle, curArtist = '') {
      if (freshFilterMode === 'beats' || freshFilterMode === 'songs' || freshFilterMode === 'tropical') return freshFilterMode;
      return (beatRe.test(normText(curTitle || '')) || beatChannelRe.test(normText(curArtist || ''))) ? 'beats' : 'songs';
    }
    function setFreshFilterMode(mode) {
      if (mode !== 'auto' && mode !== 'songs' && mode !== 'beats' && mode !== 'tropical') return freshFilterMode;
      freshFilterMode = mode;
      if (mode === 'tropical' && selectedBeatGenre) {
        const hit = BEAT_GENRES.find(g => g[0] === selectedBeatGenre);
        if (!hit || !hit[2]) { selectedBeatGenre = ''; try { localStorage.removeItem(GENRE_KEY); } catch (_) {} }
      }
      try { localStorage.setItem(FILTER_KEY, mode); } catch (_) {}
      fetchFreshMusicBatch(true);
      renderFreshMusicShelf();
      return freshFilterMode;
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
      const lang = (navigator.language || 'es-US').split('-');
      return { client: { hl: lang[0] || 'es', gl: (lang[1] || 'US').toUpperCase(), clientName: isDesk ? 'WEB' : 'MWEB', clientVersion: isDesk ? '2.20261125.01.00' : '2.20261125.00.00' } };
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
      if (!forceNew && (Date.now() - lastFreshFetchAt) < 12000 && freshPool.length >= 6) return freshPool;
      lastFreshFetchAt = Date.now();
      const run = (async () => {
        try {
          const curId = extractVideoId(location.href);
          const snap = getTasteSnapshot();
          const intent = getActiveIntent(snap.title, snap.artist);
          const activeGenre = activeGenreFor(intent);
          const [seedA, seedB] = await Promise.all([
            resolveDiscoverySeed(snap, false, intent, activeGenre),
            resolveDiscoverySeed(snap, true, intent, activeGenre)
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
          const snapTropical = isTropicalCtx(snap);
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
            if (!title || /\b(LIVE|EN VIVO|DIRECTO|AO VIVO|EN DIRECT)\b/i.test(title + ' ' + durTxt)) continue;
            if (durSec > 0 && (durSec < 55 || durSec > 840)) continue;
            const normTitle = normText(title);
            if (isBlacklisted(id, author || title) || noiseRe.test(normTitle)) continue;
            const isBeat = beatRe.test(normTitle);
            if (!matchesIntentCandidate(title, rawAuth, intent)) continue;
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
            const isTropical = tropicalRe.test(normText(title + ' ' + rawAuth));
            const score = scoreMusicCandidate({
              id, rawText: title + ' ' + rawAuth, candTitle: title, candAuthor: author,
              order: ord++, durSec, progW: watched, curSongTokens, curAuthor,
              curFormats: new Set(), curIsNoise: false
            }) + ((intent === 'beats' || intent === 'tropical') && isBeat ? 14 : 0)
              + (isTropical ? ((snapTropical || intent === 'tropical') ? 16 : (intent === 'beats' ? 8 : 4)) : 0);
            batch.push({ id, title, author: rawAuth.split(/[•·|\n]/)[0].trim() || author, authorKey: author || id, durTxt: durTxt || '', score, songSig: sig, intent, genre: activeGenre, isHeard: false });
          }
          if (batch.length) {
            batch.sort((a, b) => b.score - a.score);
            const keep = forceNew ? [] : freshPool.filter(x => (!x.intent || x.intent === intent) && ((x.genre || '') === activeGenre) && !isBlacklisted(x.id, x.authorKey) && !playedIds.has(x.id) && !trackLedger[x.id] && !batch.some(b => b.id === x.id));
            freshPool = [...batch, ...keep].slice(0, 28);
            saveJson(FRESH_KEY, freshPool);
          }
          freshInFlight = null;
          renderFreshMusicShelf();
          curateVisibleFeed();
          return freshPool;
        } catch (_) {
          freshInFlight = null;
          renderFreshMusicShelf();
          return freshPool;
        }
        finally { freshInFlight = null; }
      })();
      freshInFlight = run;
      return run;
    }
  ''';
