// browser_media_script_seed.part.dart — Semillas de búsqueda con cuota tropical/caribeña para `musicaTE`.
//
// QUÉ HACE:
// Resuelve las 2 semillas paralelas de `fetchFreshMusicBatch`: la principal consulta al motor Dart
// (`nanoMusicDiscoveryQuery`) y la alterna usa ángulos locales. En modo Beats la semilla alterna
// explora la familia tropical/caribeña pura (siempre si la pista ya es tropical, 40 % si no).
//
// CÓMO FUNCIONA:
// - Reporta al motor Dart el tiempo escuchado de la pista ANTERIOR (`lastVid*`) para el bandit.
// - Solo convierte `mix` en `canciones` cuando la intención es Temas (no rompe beats "mix").
// - Descarta tokens estructurales de beats (`stopWords`) como semillas.
//
// POR QUÉ EXISTE:
// Separa la generación de consultas del cliente Innertube (`_mediaFreshScript`) (< 199 líneas, SRP).

part of 'browser_media_script.dart';

const String _mediaSeedScript = r'''
    let activeVidId = '', activeVidSec = 0, activeVidDur = 0;
    let pendingFbSec = 0, pendingFbDur = 0;
    // Registra el progreso real de la pista actual y archiva la anterior al cambiar de video.
    function notePlaybackProgress(vidId, posSec, durSec) {
      if (!vidId) return;
      const p = Number.isFinite(posSec) ? Math.round(posSec) : 0;
      const d = Number.isFinite(durSec) ? Math.round(durSec) : 0;
      if (vidId === activeVidId) {
        activeVidSec = Math.max(activeVidSec, p);
        if (d > 0) activeVidDur = d;
      } else {
        if (activeVidId && activeVidDur >= 25) {
          pendingFbSec = activeVidSec; pendingFbDur = activeVidDur;
        }
        activeVidId = vidId; activeVidSec = p; activeVidDur = d;
      }
    }
    // Catálogo compacto de chips seleccionables en la estantería: [tag, etiqueta, esTropical].
    const BEAT_GENRES = [
      ['', 'Todos', 1], ['rap_improvisacion', 'Improvisar', 0], ['drill', 'Drill', 0],
      ['detroit', 'Detroit', 0], ['afro', 'Afrobeat', 1], ['trap', 'Trap', 0],
      ['boombap', 'Boom Bap', 0], ['conciencia_beat', 'Conciencia', 0],
      ['mambo_merengue', 'Mambo', 1], ['bachata_beat', 'Bachata', 1],
      ['dancehall', 'Dancehall', 1], ['dembow', 'Dembow', 1], ['reggaeton', 'Reggaetón', 1],
      ['salsa_beat', 'Salsa', 1], ['bomba_plena', 'Bomba', 1], ['happy_upbeat', 'Feliz', 1],
      ['champeta', 'Champeta', 1], ['cumbia_beat', 'Cumbia', 1], ['baile_funk', 'Baile Funk', 1],
      ['uk_garage', 'UK Garage', 0], ['rnb', 'R&B', 0], ['lofi', 'Lo-Fi', 0],
      ['plugg', 'Pluggnb', 0], ['phonk', 'Phonk', 0]
    ];
    // Chips seleccionables para música con voz (modo Temas).
    const SONG_GENRES = [
      ['', 'Todos'], ['urbano_caribe_songs', 'Reggaetón'], ['salsa_tropical', 'Salsa'],
      ['bachata_merengue', 'Bachata/Merengue'], ['cumbia_latina', 'Cumbia/Vallenato'],
      ['rap_hiphop_songs', 'Rap/Hip-Hop'], ['world_afro_songs', 'Afro/Mundial'],
      ['rnb_soul_songs', 'R&B/Soul'], ['corridos_songs', 'Corridos'],
      ['pop_synth', 'Pop'], ['rock_alt', 'Rock'], ['indie_pop', 'Indie'],
      ['techno_melodic', 'Electrónica'], ['jazz_funk', 'Jazz/Funk'],
      ['metal_hard', 'Metal'], ['soundtrack_epic', 'Orquestal']
    ];
    const GENRE_KEY = '__nanoBeatGenre_v1', SONG_GENRE_KEY = '__nanoSongGenre_v1';
    let selectedBeatGenre = (() => { try { return String(localStorage.getItem(GENRE_KEY) || '').trim(); } catch (_) { return ''; } })();
    let selectedSongGenre = (() => { try { return String(localStorage.getItem(SONG_GENRE_KEY) || '').trim(); } catch (_) { return ''; } })();
    const activeGenreFor = intent => (intent === 'beats' || intent === 'tropical') ? selectedBeatGenre : (intent === 'songs' ? selectedSongGenre : '');
    function setBeatGenre(tag) {
      selectedBeatGenre = String(tag || '').trim();
      try { selectedBeatGenre ? localStorage.setItem(GENRE_KEY, selectedBeatGenre) : localStorage.removeItem(GENRE_KEY); } catch (_) {}
      if (selectedBeatGenre && freshFilterMode !== 'beats' && freshFilterMode !== 'tropical') {
        freshFilterMode = 'beats'; try { localStorage.setItem(FILTER_KEY, 'beats'); } catch (_) {}
      }
      fetchFreshMusicBatch(true);
      renderFreshMusicShelf();
      return selectedBeatGenre;
    }
    function setSongGenre(tag) {
      selectedSongGenre = String(tag || '').trim();
      try { selectedSongGenre ? localStorage.setItem(SONG_GENRE_KEY, selectedSongGenre) : localStorage.removeItem(SONG_GENRE_KEY); } catch (_) {}
      if (selectedSongGenre && freshFilterMode !== 'songs') {
        freshFilterMode = 'songs'; try { localStorage.setItem(FILTER_KEY, 'songs'); } catch (_) {}
      }
      fetchFreshMusicBatch(true);
      renderFreshMusicShelf();
      return selectedSongGenre;
    }
    const SEED_ANGLES = {
      beats: ['base de rap para improvisar rapear 90 bpm instrumental', 'type beat 2026 instrumental', 'freestyle beat nuevo 2026', 'rap conciencia reflexivo beat instrumental 2026', 'hard detroit michigan 808 flow beat 2026', 'melodic sample drill 808 beat 2026', 'happy upbeat feel good beat instrumental 2026'],
      tropicalBeats: ['mambo dominicano merengue urbano beat instrumental 2026', 'bachata mambo flow alegre pista instrumental', 'beat feliz alegre verano flow instrumental 2026', 'instrumental flow alegre tropical caribeño bailable', 'dembow type beat instrumental 2026', 'dancehall riddim instrumental 2026', 'afro caribe tropical beat instrumental', 'reggaeton perreo type beat 2026', 'bomba y plena flow caribeño beat instrumental', 'moombahton tropical instrumental beat', 'salsa urbana type beat instrumental', 'cumbia rap type beat instrumental', 'champeta urbana instrumental beat'],
      songs: ['estrenos canciones nuevas 2026', 'artistas similares tema oficial', 'hidden gems official audio', 'nuevos lanzamientos video oficial', 'live session estudio oficial'],
      tropicalSongs: ['tropical caribe estrenos 2026 oficial', 'salsa bachata merengue nuevos lanzamientos', 'dancehall reggae nuevos artistas oficial', 'cumbia champeta tropical joyas oficial', 'afrobeats caribe estrenos video oficial']
    };

    // Contexto tropical: título, artista o los 3 gustos más fuertes del perfil.
    const isTropicalCtx = snap => tropicalRe.test(normText(
      (snap.title || '') + ' ' + (snap.artist || '') + ' ' + (snap.tokens || []).slice(0, 3).join(' ')
    ));

    // Pide al motor Dart la siguiente consulta y le entrega el tiempo escuchado de la pista previa.
    async function askNativeSeed(snap, intent, genre = '') {
      try {
        if (!window.flutter_inappwebview?.callHandler) return null;
        const vid = document.querySelector('video');
        const curId = new URLSearchParams(location.search).get('v') || location.pathname;
        const curSec = vid && Number.isFinite(vid.currentTime) ? Math.round(vid.currentTime) : 0;
        const curDur = vid && Number.isFinite(vid.duration) ? Math.round(vid.duration) : 0;
        notePlaybackProgress(curId, curSec, curDur);
        const fbSec = pendingFbSec, fbDur = pendingFbDur;
        pendingFbSec = 0; pendingFbDur = 0;
        const res = await Promise.race([
          window.flutter_inappwebview.callHandler('nanoMusicDiscoveryQuery', {
            title: snap.title, artist: snap.artist, tokens: snap.tokens,
            authors: snap.authors, intent, genre, desktop: location.hostname.startsWith('www.'),
            playedSec: fbSec, durationSec: fbDur
          }),
          new Promise(r => setTimeout(() => r(null), 340))
        ]);
        if (!res?.query) return null;
        const q = String(res.query);
        return { query: intent === 'songs' ? q.replace(/\bmix\b/gi, 'canciones') : q, label: String(res.label || 'Descubrimiento') };
      } catch (_) { return null; }
    }

    async function resolveDiscoverySeed(snap, altSlot = false, intent = 'songs', genre = '') {
      if (!altSlot || genre) {
        const native = await askNativeSeed(snap, intent, genre);
        if (native) return native;
        if (genre) {
          const hit = BEAT_GENRES.find(g => g[0] === genre) || SONG_GENRES.find(g => g[0] === genre);
          const lbl = hit ? hit[1] : genre;
          const isSong = intent === 'songs';
          const suffix = isSong
            ? (altSlot ? ' canciones nuevas official audio 2026' : ' estrenos video oficial 2026')
            : (altSlot ? ' freestyle beat instrumental 2026' : ' type beat instrumental 2026');
          return { query: lbl + suffix, label: (isSong ? 'Temas · ' : 'Beats · ') + lbl };
        }
      }
      const isBeats = intent === 'beats' || intent === 'tropical';
      const tropical = intent === 'tropical' || isTropicalCtx(snap);
      // En modo Tropical o semilla alterna de Beats: garantiza presencia tropical/caribeña real.
      const pureTropical = intent === 'tropical' || (altSlot && isBeats && (tropical || Math.random() < 0.4));
      const angles = isBeats
        ? (tropical || pureTropical ? SEED_ANGLES.tropicalBeats : SEED_ANGLES.beats)
        : (tropical ? SEED_ANGLES.tropicalSongs : SEED_ANGLES.songs);
      const prefix = isBeats ? 'Beats · ' : 'Temas · ';
      if (pureTropical) {
        const fresh = angles.filter(q => !recentJsQueries.includes(q));
        const pool = fresh.length ? fresh : angles;
        return { query: pool[Math.floor(Math.random() * pool.length)], label: 'Beats · Tropical & Caribe' };
      }
      const blocked = extractMusicTokens(snap.title || '');
      const tokPool = (snap.tokens || []).filter(t => !blocked.has(t) && !stopWords.has(t));
      const authPool = (snap.authors || []).filter(a => a !== snap.artist);
      const seeds = intent === 'beats' ? [...tokPool, ...authPool] : (altSlot ? [...tokPool, ...authPool] : [...authPool, ...tokPool]);
      const base = seeds.length ? seeds[(altSlot ? Math.floor(seeds.length / 2) : 0) % seeds.length] : (snap.artist || 'musica');
      for (let i = 0; i < 6; i++) {
        const q = (base + ' ' + angles[(i + (altSlot ? 2 : 0)) % angles.length]).trim();
        if (!recentJsQueries.includes(q)) return { query: q, label: prefix + base };
      }
      return { query: base + (intent === 'beats' ? ' type beat 2026' : ' estreno oficial 2026'), label: prefix + base };
    }
  ''';
