// browser_media_script_shelf.part.dart — Estantería visual de música/beats nuevos y curación del feed.
//
// QUÉ HACE: Renderiza en YouTube la estantería `✨` (`Auto · Temas · Beats · 🌴 Tropical` + chips
// de género + modo radio + 14 tarjetas), limpia `&list=RD*` y atenúa pistas ya escuchadas.
// CÓMO FUNCIONA: 100 % Trusted-Types safe (`createElement`/`textContent`), preserva scroll 90/120 Hz.
// POR QUÉ EXISTE: Control directo de música y beats nuevos en YouTube (< 199 líneas).

part of 'browser_media_script.dart';

const String _mediaShelfScript = r'''
    // Usa la paleta de YouTube para que el panel siga el tema activo de la página.
    function ensureShelfStyle() {
      if (document.getElementById('__nano-fresh-css')) return;
      const st = document.createElement('style');
      st.id = '__nano-fresh-css';
      st.textContent = `
        #__nano-fresh-music-shelf {
          --nf-surface: #f2f2f2;
          --nf-text: #0f0f0f;
          --nf-secondary: #505050;
          --nf-pill-on: rgba(15,15,15,0.16);
        }
        html[dark] #__nano-fresh-music-shelf {
          --nf-surface: #212121;
          --nf-text: #f1f1f1;
          --nf-secondary: #aaa;
          --nf-pill-on: rgba(255,255,255,0.24);
        }
        #__nano-fresh-music-shelf{margin:8px 10px 10px;padding:10px 12px;border-radius:14px;background:var(--yt-spec-raised-background,var(--nf-surface));color:var(--yt-spec-text-primary,var(--nf-text));border:1px solid rgba(128,128,128,0.18);font-family:Roboto,system-ui,sans-serif}
        #__nano-fresh-music-shelf .nf-hd{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:6px}
        #__nano-fresh-music-shelf .nf-tt{font-size:13px;font-weight:700;opacity:.94;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0}
        #__nano-fresh-music-shelf .nf-btn{border:none;border-radius:999px;padding:5px 11px;font-size:11.5px;font-weight:600;cursor:pointer;background:rgba(128,128,128,0.20);color:inherit;white-space:nowrap;flex-shrink:0}
        #__nano-fresh-music-shelf .nf-pills{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:6px}
        #__nano-fresh-music-shelf .nf-genres{display:flex;gap:5px;overflow-x:auto;margin-bottom:8px;padding-bottom:2px;scrollbar-width:none;-webkit-overflow-scrolling:touch}
        #__nano-fresh-music-shelf .nf-genres::-webkit-scrollbar{display:none}
        #__nano-fresh-music-shelf .nf-pill{border:1px solid transparent;border-radius:999px;padding:3px 10px;font-size:11px;font-weight:600;cursor:pointer;background:rgba(128,128,128,0.14);color:inherit;opacity:.78;white-space:nowrap;flex-shrink:0}
        #__nano-fresh-music-shelf .nf-pill[data-on="1"]{background:var(--nf-pill-on);border-color:rgba(128,128,128,0.38);opacity:1}
        #__nano-fresh-music-shelf .nf-acts{display:flex;align-items:center;gap:6px;flex-shrink:0}
        #__nano-fresh-music-shelf .nf-row{display:flex;gap:10px;overflow-x:auto;padding-bottom:4px;scroll-snap-type:x mandatory;-webkit-overflow-scrolling:touch}
        #__nano-fresh-music-shelf .nf-card{flex:0 0 148px;scroll-snap-align:start;cursor:pointer;text-decoration:none;color:inherit;display:flex;flex-direction:column;gap:4px}
        #__nano-fresh-music-shelf .nf-th{position:relative;width:148px;height:83px;border-radius:10px;overflow:hidden;background:rgba(0,0,0,.2)}
        #__nano-fresh-music-shelf .nf-th img{width:100%;height:100%;object-fit:cover;display:block}
        #__nano-fresh-music-shelf .nf-dur{position:absolute;right:5px;bottom:4px;padding:1px 5px;border-radius:4px;background:rgba(0,0,0,.78);color:#fff;font-size:10.5px;font-weight:600}
        #__nano-fresh-music-shelf .nf-ct{font-size:12px;font-weight:600;line-height:1.25;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
        #__nano-fresh-music-shelf .nf-ca{font-size:11px;color:var(--yt-spec-text-secondary,var(--nf-secondary));white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
        [data-nano-heard="1"]{opacity:.46!important;transition:opacity .2s}
      `;
      (document.head || document.documentElement).appendChild(st);
    }

    function renderFreshMusicShelf() {
      if (!isYtWebHost() || document.fullscreenElement || innerWidth < 280 || innerHeight < 250) return;
      const isWatch = location.pathname === '/watch';
      const hasMusicCtx = isWatch || window.__nanoYouTubeMusicMode || Object.keys(trackLedger).length > 0;
      if (!hasMusicCtx) return;
      const curId = extractVideoId(location.href);
      const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      const curIntent = getActiveIntent(curMeta.title || '', curMeta.artist || '');
      const curGenre = activeGenreFor(curIntent);
      const items = freshPool.filter(x => x.id !== curId && (!x.intent || x.intent === curIntent) && ((x.genre || '') === curGenre) && !isBlacklisted(x.id, x.authorKey) && !playedIds.has(x.id) && !trackLedger[x.id]).slice(0, 14);
      let shelf = document.getElementById('__nano-fresh-music-shelf');
      if (!items.length && !shelf) return;
      const anchor = isWatch
        ? (document.querySelector('#related, #secondary-inner, ytm-item-section-renderer[section-identifier="related-items"], ytm-single-column-watch-next-results-renderer lazy-list'))
        : (document.querySelector('ytm-rich-grid-renderer, ytd-rich-grid-renderer'));
      if (!anchor || !anchor.parentElement) return;
      ensureShelfStyle();
      if (!shelf) { shelf = document.createElement('section'); shelf.id = '__nano-fresh-music-shelf'; }
      shelf.style.marginTop = isWatch ? '8px' : '46px';
      if (shelf.nextSibling !== anchor) anchor.parentElement.insertBefore(shelf, anchor);
      while (shelf.firstChild) shelf.removeChild(shelf.firstChild);

      const hd = document.createElement('div'); hd.className = 'nf-hd';
      const tt = document.createElement('div'); tt.className = 'nf-tt';
      tt.textContent = '✨ ' + freshShelfLabel;
      const acts = document.createElement('div'); acts.className = 'nf-acts';
      const rBtn = document.createElement('button'); rBtn.className = 'nf-btn'; rBtn.type = 'button';
      const rLabels = { vibe: '🎯 Vibe', balanced: '⚖️ Mix', explorer: '🧭 Explorar' };
      const rOrder = ['vibe', 'balanced', 'explorer'];
      rBtn.textContent = rLabels[radioMode] || rLabels.balanced;
      rBtn.addEventListener('click', e => {
        e.preventDefault(); e.stopPropagation();
        const nextM = rOrder[(rOrder.indexOf(radioMode) + 1) % rOrder.length];
        setRadioMode(nextM);
        rBtn.textContent = rLabels[nextM];
      });
      const btn = document.createElement('button'); btn.className = 'nf-btn'; btn.type = 'button';
      btn.textContent = '↻ Nuevas';
      btn.addEventListener('click', e => {
        e.preventDefault(); e.stopPropagation();
        btn.textContent = 'Buscando...';
        fetchFreshMusicBatch(true).finally(() => { btn.textContent = '↻ Nuevas'; });
      });
      acts.appendChild(rBtn); acts.appendChild(btn);
      hd.appendChild(tt); hd.appendChild(acts); shelf.appendChild(hd);

      const pills = document.createElement('div'); pills.className = 'nf-pills';
      for (const [mode, label] of [['auto', 'Auto'], ['songs', 'Temas'], ['beats', 'Beats'], ['tropical', '🌴 Tropical']]) {
        const p = document.createElement('button'); p.className = 'nf-pill'; p.type = 'button';
        p.textContent = label;
        if (freshFilterMode === mode) p.setAttribute('data-on', '1');
        p.addEventListener('click', e => {
          e.preventDefault(); e.stopPropagation();
          for (const sib of pills.children) sib.removeAttribute('data-on');
          p.setAttribute('data-on', '1');
          setFreshFilterMode(mode);
        });
        pills.appendChild(p);
      }
      shelf.appendChild(pills);

      if (freshFilterMode === 'beats' || freshFilterMode === 'tropical' || freshFilterMode === 'songs') {
        const gRow = document.createElement('div'); gRow.className = 'nf-genres';
        const isSongs = freshFilterMode === 'songs';
        const list = isSongs ? SONG_GENRES : (freshFilterMode === 'tropical' ? BEAT_GENRES.filter(g => g[2]) : BEAT_GENRES);
        const curSel = isSongs ? selectedSongGenre : selectedBeatGenre;
        let activeChip = null;
        for (const [gTag, gLabel] of list) {
          const gp = document.createElement('button'); gp.className = 'nf-pill'; gp.type = 'button';
          gp.textContent = gLabel;
          if (curSel === gTag) { gp.setAttribute('data-on', '1'); activeChip = gp; }
          gp.addEventListener('click', e => {
            e.preventDefault(); e.stopPropagation();
            isSongs ? setSongGenre(gTag) : setBeatGenre(gTag);
          });
          gRow.appendChild(gp);
        }
        shelf.appendChild(gRow);
        if (activeChip && curSel) requestAnimationFrame(() => { try { activeChip.scrollIntoView({ inline: 'center', block: 'nearest' }); } catch (_) {} });
      }

      const row = document.createElement('div'); row.className = 'nf-row';
      if (!items.length) {
        const msg = document.createElement('div'); msg.className = 'nf-ca';
        msg.style.padding = '12px 4px';
        msg.textContent = freshInFlight ? 'Buscando pistas nuevas...' : 'Sin resultados nuevos — toca ↻ Nuevas';
        row.appendChild(msg);
      }
      for (const it of items) {
        const card = document.createElement('a'); card.className = 'nf-card';
        card.href = '/watch?v=' + encodeURIComponent(it.id);
        card.addEventListener('click', e => { e.preventDefault(); e.stopPropagation(); spaNavigateWatch(it.id, card); });
        const th = document.createElement('div'); th.className = 'nf-th';
        const img = document.createElement('img'); img.loading = 'lazy';
        img.src = 'https://i.ytimg.com/vi/' + encodeURIComponent(it.id) + '/mqdefault.jpg';
        th.appendChild(img);
        if (it.durTxt) { const d = document.createElement('span'); d.className = 'nf-dur'; d.textContent = it.durTxt; th.appendChild(d); }
        const ct = document.createElement('div'); ct.className = 'nf-ct'; ct.textContent = it.title;
        const ca = document.createElement('div'); ca.className = 'nf-ca'; ca.textContent = it.author;
        card.appendChild(th); card.appendChild(ct); card.appendChild(ca);
        row.appendChild(card);
      }
      shelf.appendChild(row);
    }

    function curateVisibleFeed() {
      if (!isYtWebHost()) return;
      const curId = extractVideoId(location.href);
      for (const a of document.querySelectorAll('a[href*="watch?v="]')) {
        if (a.closest('#__nano-fresh-music-shelf')) continue;
        const id = extractVideoId(a.href);
        if (!id) continue;
        try {
          const u = new URL(a.href, location.href);
          if ((u.searchParams.get('list') || '').startsWith('RD')) {
            u.searchParams.delete('list'); u.searchParams.delete('index'); u.searchParams.delete('start_radio');
            a.href = u.pathname + u.search;
          }
        } catch (_) {}
        const card = a.closest('ytm-video-with-context-renderer,ytm-compact-video-renderer,ytm-rich-item-renderer,ytd-compact-video-renderer,ytd-rich-item-renderer,yt-lockup-view-model');
        if (card && id !== curId) {
          const prog = parseFloat(card.querySelector('.thumbnail-overlay-resume-playback-progress,#progress,.ytThumbnailOverlayProgressBarHostWatchedProgressBarSegment')?.style?.width || '0') || 0;
          if (playedIds.has(id) || trackLedger[id] || prog >= 50) card.setAttribute('data-nano-heard', '1');
          else card.removeAttribute('data-nano-heard');
        }
      }
    }

    function scheduleFreshDiscovery(delayMs = 950) {
      if (!isYtWebHost()) return;
      if (freshTimer) clearTimeout(freshTimer);
      freshTimer = setTimeout(() => {
        freshTimer = null;
        if (location.pathname === '/') activateDiscoveryChip();
        curateVisibleFeed();
        const curId = extractVideoId(location.href);
        const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
        const curIntent = getActiveIntent(curMeta.title || '', curMeta.artist || '');
        const curGenre = activeGenreFor(curIntent);
        const hasStaleIntent = freshPool.some(x => (x.intent && x.intent !== curIntent) || ((x.genre || '') !== curGenre));
        const avail = freshPool.filter(x => x.id !== curId && (!x.intent || x.intent === curIntent) && ((x.genre || '') === curGenre) && !isBlacklisted(x.id, x.authorKey) && !playedIds.has(x.id) && !trackLedger[x.id]);
        if (avail.length >= 6 && !hasStaleIntent) renderFreshMusicShelf();
        else fetchFreshMusicBatch(hasStaleIntent);
      }, delayMs);
    }
  ''';
