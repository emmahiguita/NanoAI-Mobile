// browser_media_script_queue.part.dart — Cola musical híbrida (DOM + Innertube) y navegación SPA limpia.
//
// QUÉ HACE: Gestiona `nextRandom`, `prevTrack`, `autoAdvanceIfEnded` y `spaNavigateWatch`
// fusionando candidatos inéditos del DOM con `freshPool` de `/youtubei/v1/search`.
// CÓMO FUNCIONA: Navega por enlace SPA limpio (`/watch?v=ID` sin `list=RD*`) manteniendo vivo
// el audio en 2º plano (respaldo 380 ms) y dedupando Top-K por artista y `songSig`.
// POR QUÉ EXISTE: Garantiza pistas nuevas en Siguiente y Auto-avance (< 199 líneas).

part of 'browser_media_script.dart';

const String _mediaQueueScript = r'''
    const HIST_KEY = '__nanoHistUrls_v1', AUTO_KEY = '__nanoAutoPlayUntil';
    const historyUrls = loadJson(HIST_KEY, []);
    let autoNextTimer = null, pendingAutoPlay = false;

    const armAutoPlay = (ms = 12000) => {
      pendingAutoPlay = true;
      try { sessionStorage.setItem(AUTO_KEY, String(Date.now() + ms)); } catch (_) {}
    };
    const clearAutoPlay = () => {
      pendingAutoPlay = false;
      try { sessionStorage.removeItem(AUTO_KEY); } catch (_) {}
    };
    const isAutoPlayActive = () => {
      if (pendingAutoPlay) return true;
      try { return Number(sessionStorage.getItem(AUTO_KEY) || 0) > Date.now(); } catch (_) { return false; }
    };
    const clearAutoNext = () => { if (autoNextTimer) { clearTimeout(autoNextTimer); autoNextTimer = null; } };

    const rememberCurrent = () => {
      const id = extractVideoId(location.href);
      if (!id) return;
      if (playedIds.has(id)) playedIds.delete(id);
      playedIds.add(id);
      while (playedIds.size > 160) playedIds.delete(playedIds.values().next().value);
      saveJson(PLAYED_KEY, Array.from(playedIds));
      rememberTrackPlay(id);
      if (freshPool.length) {
        freshPool = freshPool.filter(x => x.id !== id);
        saveJson(FRESH_KEY, freshPool);
      }
      if (historyUrls[historyUrls.length - 1] !== location.href) {
        historyUrls.push(location.href);
        if (historyUrls.length > 30) historyUrls.shift();
        saveJson(HIST_KEY, historyUrls);
      }
    };

    const hasHistoryTrack = () => historyUrls.length > 1;

    // Navegación SPA limpia sin `list=RD*` para mantener el decodificador de audio activo en 2º plano.
    function spaNavigateWatch(videoId, linkEl) {
      if (!videoId) return false;
      const cleanPath = '/watch?v=' + encodeURIComponent(videoId);
      armAutoPlay(12000); userPaused = false; bgRetries = 0; markBackground(7000);
      try {
        let navA = linkEl;
        if (navA) {
          const u = new URL(navA.href, location.href);
          if ((u.searchParams.get('list') || '').startsWith('RD') || extractVideoId(navA.href) !== videoId) {
            navA.href = cleanPath;
          }
        } else {
          navA = document.getElementById('__nano-spa-anchor');
          if (!navA) {
            navA = document.createElement('a');
            navA.id = '__nano-spa-anchor';
            navA.style.display = 'none';
            (document.body || document.documentElement).appendChild(navA);
          }
          navA.href = cleanPath;
        }
        navA.click();
      } catch (_) {
        location.assign(cleanPath);
        return true;
      }
      setTimeout(() => {
        if (!userPaused && extractVideoId(location.href) !== videoId) location.assign(cleanPath);
      }, 380);
      return true;
    }

    // Construye un pool Top-K ortogonal por artista Y por canción (aprox. DPP sin clones).
    function selectDiverseTop(pool, k = 8) {
      const picked = [], seenAuthors = new Set(), seenSigs = new Set();
      for (const item of pool) {
        if (seenAuthors.has(item.authorKey) || (item.songSig && seenSigs.has(item.songSig))) continue;
        seenAuthors.add(item.authorKey);
        if (item.songSig) seenSigs.add(item.songSig);
        picked.push(item);
        if (picked.length >= k) return picked;
      }
      for (const item of pool) {
        if (picked.length >= k) break;
        if (!picked.includes(item) && (!item.songSig || !seenSigs.has(item.songSig))) picked.push(item);
      }
      return picked;
    }

    function mergeFreshAndDomPool(curId, ranked) {
      const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      const curSig = songSignature(curMeta.title || '', curMeta.artist || '');
      const curAuth = cleanAuthorName(curMeta.artist), intent = getActiveIntent(curMeta.title || '', curMeta.artist || '');
      const curGenre = activeGenreFor(intent);
      const byId = new Map();
      for (const f of freshPool) {
        if (!f?.id || f.id === curId || playedIds.has(f.id) || trackLedger[f.id] || isBlacklisted(f.id, f.authorKey)) continue;
        if ((f.intent && f.intent !== intent) || ((f.genre || '') !== curGenre) || (curSig && f.songSig && f.songSig === curSig)) continue;
        const rIdx = f.authorKey ? recentAuthors.indexOf(f.authorKey) : -1;
        const pen = (curAuth && f.authorKey === curAuth) ? 26 : (rIdx >= 0 ? (recentAuthors.length - 1 - rIdx < 4 ? 26 : 14) : 0);
        const genreBoost = curGenre ? 20 : 0;
        byId.set(f.id, { ...f, score: Math.max(8, (f.score || 26) + 8 + genreBoost - pen), isHeard: false });
      }
      for (const d of ranked) {
        if (d.isHeard || playedIds.has(d.id) || trackLedger[d.id] || byId.has(d.id)) continue;
        if (!matchesIntentCandidate(d.title, d.author, intent)) continue;
        byId.set(d.id, d);
      }
      return Array.from(byId.values()).sort((a, b) => b.score - a.score);
    }

    function sampleAndGo(pool, mmr) {
      const bestScore = pool[0].score;
      const qualityPool = pool.filter(c => c.score >= Math.max(8, bestScore * 0.45));
      const top = selectDiverseTop(qualityPool.length ? qualityPool : pool.slice(0, 4), mmr.topK);
      const total = top.reduce((s, c) => s + (c.score * c.score), 0);
      let r = Math.random() * total, chosen = top[0];
      for (const c of top) { r -= (c.score * c.score); if (r <= 0) { chosen = c; break; } }
      playedIds.add(chosen.id);
      saveJson(PLAYED_KEY, Array.from(playedIds));
      freshPool = freshPool.filter(x => x.id !== chosen.id);
      saveJson(FRESH_KEY, freshPool);
      if (freshPool.length < 10) fetchFreshMusicBatch(false);
      return spaNavigateWatch(chosen.id, chosen.a || null);
    }

    function pickAndNavigate(curId, ranked) {
      const mmr = getEffectiveMmr();
      const unheard = mergeFreshAndDomPool(curId, ranked);
      if (unheard.length) return sampleAndGo(unheard, mmr);

      // Si las 12 tarjetas del DOM ya fueron escuchadas, pide un lote nuevo a Innertube al vuelo (~250ms).
      const beforeHref = location.href;
      fetchFreshMusicBatch(true).then(batch => {
        if (userPaused || location.href !== beforeHref) return;
        const retryPool = mergeFreshAndDomPool(curId, collectRankedCandidates(curId));
        if (retryPool.length) { sampleAndGo(retryPool, mmr); return; }
        let fb = ranked.filter(c => !playedIds.has(c.id));
        if (!fb.length) fb = ranked;
        if (fb.length) sampleAndGo(fb, mmr);
      });
      return true;
    }

    function nextRandom(wasManualSkip = true) {
      clearAutoNext();
      const curId = extractVideoId(location.href);
      const activeMedia = selected();
      const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      if (curId) {
        notePlaybackProgress(curId, activeMedia?.currentTime || 0, activeMedia?.duration || 0);
        rememberCurrent();
        rememberAuthor(curMeta.artist);
        recordTrackFeedback(curMeta, activeMedia?.currentTime || 0, activeMedia?.duration || 0, wasManualSkip);
      }
      return pickAndNavigate(curId, collectRankedCandidates(curId));
    }

    function prevTrack() {
      clearAutoNext();
      while (historyUrls.length > 1) {
        const last = historyUrls.pop();
        if (last !== location.href) {
          saveJson(HIST_KEY, historyUrls);
          const id = extractVideoId(last);
          if (id) return spaNavigateWatch(id, null);
          armAutoPlay(12000); userPaused = false; bgRetries = 0;
          location.assign(last);
          return true;
        }
      }
      const prevBtn = button('previous');
      if (prevBtn) { armAutoPlay(12000); userPaused = false; try { prevBtn.click(); return true; } catch (_) {} }
      if (history.length > 1) { armAutoPlay(12000); userPaused = false; history.back(); return true; }
      return false;
    }

    function autoAdvanceIfEnded() {
      if (userPaused || isAdPlaying() || location.pathname !== '/watch') return false;
      const active = selected() || selectedVideo();
      if (!active || !active.ended) return false;
      return nextRandom(false);
    }
  ''';
