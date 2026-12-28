// browser_media_script_candidates.part.dart — Tokenizador acústico y extractor DOM 2026 de candidatos.
//
// QUÉ HACE:
// - Normaliza títulos, limpia nombres de canal (`cleanAuthorName`) y calcula `songSignature` anti-clones.
// - Escanea tarjetas de recomendación en `m.youtube.com`, `www.youtube.com` (`lockupViewModel`) y
//   `music.youtube.com` (`watch?v=`), además de activar chips 2026 (`chip-view-model`).
//
// POR QUÉ EXISTE:
// Aísla la lectura léxica y del DOM de la puntuación de afinidad (`< 199` líneas físicas, SRP).

part of 'browser_media_script.dart';

const String _mediaCandidatesScript = r'''
    const stopWords = new Set([
      'official','oficial','video','audio','music','musica','lyrics','letra','prod','by',
      'free','gratis','para','con','del','las','los','una','uno','the','and','feat','ft',
      'hd','4k','hq','new','nuevo','2024','2025','2026','2027','youtube','song','cancion','full',
      'remaster','remastered','visualizer','videoclip','version',
      'type','beat','beats','bpm','instrumental','pista','base','uso','libre','copyright','download','descarga'
    ]);
    const formatRe = /\b(instrumental|karaoke|acoustic|acustico|unplugged|remix|cover|live|en\s*vivo|session|mix|type\s*beat|pista|orchestra|symphony|piano|guitar|riddim)\b/gi;
    // Beats/instrumentales (rap, trap, drill, detroit, tropical, caribe, mambo, improvisación); karaoke NO es beat.
    const beatRe = /\b(type\s*beat|instrumental|freestyle\s*beat|base\s*de\s*(?:rap|trap|dembow|reggaeton|salsa|bachata|mambo|merengue|cumbia|dancehall|champeta)|base\s*(?:rap|tropical|caribe\w*|para\s*(?:rapear|improvisar|freestyle))|pista\s*(?:de|instrumental|para\s*(?:rapear|improvisar))|para\s*(?:rapear|improvisar)|improvisaci[oó]n|batalla\s*de\s*gallos|minuto\s*libre|free\s*beat|beat\s*(?:de\b|20\d\d|tropical|caribe\w*|dembow|reggaeton|afro|mambo|merengue|bachata|alegre|feliz|para\s*(?:rapear|improvisar))|(?:drill|detroit|ditroit|flint|trap|rap|hip\s*hop|boom\s*bap|boombap|lofi|lo-fi|rnb|r&b|salsa|cumbia|dancehall|mambo|merengue|bachata|dembow|reggaeton|phonk|plugg\w*|rage|jersey|garage|baile\s*funk|corrido\w*|afro\s*trap|flow|free)\s+(?:\w+\s+){0,2}beats?|riddim|\d{2,3}\s*bpm|uso\s*libre|backing\s*track)\b/i;
    const beatChannelRe = /\b(type\s*beats?|beats?\s*(?:prod|studio|channel|music|official)|instrumentales?)\b/i;
    const karaokeRe = /\b(karaoke|sing\s*along|sin\s*voz)\b/i;
    const lyricsOnlyRe = /\b(con\s*letra|lyrics)\b/i;
    // Familia tropical/caribeña/alegre sobre texto normalizado (sin tildes: "caribeno").
    const tropicalRe = /\b(dembow|reggaeton|perreo|dancehall|riddim|reggae|dub|soca|calypso|bouyon|zouk|kompa|konpa|bomba|plena|boricua|mambo|mabo|tambora|guira|moombahton|guaracha|champeta|salsa|timba|bachata|merengue|cumbia|vallenato|afrobeats?|afro\s*trap|amapiano|baile\s*funk|funk\s*carioca|tropical|caribe\w*|caribbean|verano|summer|alegre\w*|alegria|feliz|upbeat|feel\s*good|bailable|fiesta|sabroso)\b/i;
    const noiseRe = /\b(reacci[oó]n|reaccionando|reaction|gameplay|tutorial|review|resumen|podcast|entrevista|trailer|tr[aá]iler|unboxing|noticias|news|vlog|shorts|compilation\s*fail|infravalorad[ao]s|top\s*\d+|mejores\s+canciones|canciones\s+para\s+escuchar|historia\s+de|an[aá]lisis|ranking|tier\s*list|iceberg|curiosidades|documental|explicado)\b/i;

    function normText(s) {
      return (s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    }

    // Extrae solo el nombre limpio del canal/artista preservando escrituras internacionales (Unicode).
    function cleanAuthorName(raw) {
      return normText(String(raw || '').split(/[•·|\n]/)[0])
        .replace(/(?:\s*-\s*topic|vevo)\b/g, ' ')
        .replace(/\b(oficial|official|music|canal|channel)\b/g, ' ')
        .replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, '')
        .replace(/\s+/g, ' ').trim();
    }

    // Extrae el conjunto de artistas (canal + créditos `ft.` / `x` / `,`) para limitar a 1 pista por artista.
    function extractArtistSet(title, author) {
      const set = new Set();
      const addPart = s => {
        const c = cleanAuthorName(s);
        if (c && c.length >= 2 && !stopWords.has(c)) set.add(c);
      };
      addPart(author);
      const t = normText(title || '').replace(/\([^)]*\)|\[[^\]]*\]/g, ' ');
      const dash = t.split(/\s+[-–—|]\s+/);
      if (dash.length >= 2) {
        for (const p of dash[0].split(/,|\s+(?:x|ft\.?|feat\.?|&|y)\s+/)) addPart(p);
      }
      const ftMatch = t.match(/\b(?:ft\.?|feat\.?)\s+([\p{L}\p{N}\s,&]+)/u);
      if (ftMatch) {
        for (const p of ftMatch[1].split(/,|\s+(?:x|&|y)\s+/)) addPart(p);
      }
      return set;
    }

    function extractMusicTokens(text) {
      const words = normText(text).replace(/[^\p{L}\p{N}&\s-]/gu, ' ').split(/\s+/);
      const out = new Set();
      for (const w of words) {
        if (w.length >= 2 && w.length <= 24 && !stopWords.has(w)) out.add(w);
      }
      return out;
    }

    // Huella canónica de título sin paréntesis/corchetes ni autor para cazar clones 4K/HD/Lyrics.
    function songSignature(title, author) {
      let clean = normText(title || '').replace(/\([^)]*\)|\[[^\]]*\]/g, ' ');
      const auth = cleanAuthorName(author);
      if (auth && auth.length >= 2) clean = clean.split(auth).join(' ');
      const toks = Array.from(extractMusicTokens(clean)).slice(0, 4);
      if (toks.length) return toks.join(' ');
      const fallback = clean.replace(/[^\p{L}\p{N}\s]/gu, ' ').replace(/\s+/g, ' ').trim();
      return (fallback || normText(title)).slice(0, 24).trim();
    }

    function extractFormats(text) {
      const matches = normText(text).match(formatRe) || [];
      return new Set(matches.map(m => m.replace(/\s+/g, ' ').trim()));
    }

    const parseSec = txt => {
      const m = (txt || '').trim().match(/^(?:(\d+):)?(\d{1,2}):(\d{2})$/);
      return m ? (Number(m[1] || 0) * 3600 + Number(m[2]) * 60 + Number(m[3])) : -1;
    };

    function extractVideoId(href) {
      try {
        const u = new URL(href, location.href);
        if (u.pathname.startsWith('/shorts/')) return '';
        return u.searchParams.get('v') || '';
      } catch (_) { return ''; }
    }

    function collectRankedCandidates(curId) {
      const activeMedia = selected();
      const allowLong = (activeMedia?.duration || 0) > 1800;
      const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      const curAuthor = cleanAuthorName(curMeta.artist);
      const curSig = songSignature(curMeta.title || '', curAuthor);
      const authorToks = extractMusicTokens(curAuthor);
      const curSongTokens = new Set(
        Array.from(extractMusicTokens(curMeta.title || '')).filter(t => !authorToks.has(t))
      );
      const curFormats = extractFormats(curMeta.title || '');
      const curIsNoise = noiseRe.test(normText(curMeta.title || ''));
      const byId = new Map();
      const links = document.querySelectorAll('a[href*="watch?v="]');
      let order = 0;
      for (const a of links) {
        if (a.closest('#__nano-fresh-music-shelf')) continue;
        const id = extractVideoId(a.href);
        if (!id || id === curId || byId.has(id)) continue;
        if (a.closest('ytm-promoted-sparkles-web-renderer,ytm-promoted-video-renderer,ytd-ad-slot-renderer,ytd-in-feed-ad-layout-renderer,ytm-companion-ad-renderer,ytm-comment-thread-renderer,ytd-comments,[data-ad-impressions]')) continue;
        const card = a.closest('ytm-video-with-context-renderer,ytm-compact-video-renderer,ytm-playlist-panel-video-renderer,ytm-media-item,ytm-rich-item-renderer,ytd-compact-video-renderer,ytd-rich-item-renderer,ytd-video-renderer,yt-lockup-view-model,ytmusic-responsive-list-item-renderer,ytmusic-two-row-item-renderer,ytmusic-player-queue-item') || a.parentElement;
        const inMixPanel = !!a.closest('ytm-playlist-panel-renderer,ytd-playlist-panel-renderer');
        const rawText = (card?.textContent || a.getAttribute('aria-label') || a.title || a.textContent || '').replace(/\s+/g, ' ').trim();
        if (/\b(LIVE|EN VIVO|DIRECTO|AO VIVO|EN DIRECT)\b/i.test(rawText)) continue;
        const candTitle = (card?.querySelector('h3,h4,#video-title,.media-item-headline,.compact-media-item-headline,.yt-lockup-metadata-view-model__title,.title')?.textContent || a.getAttribute('aria-label') || a.title || '').trim();
        const rawAuthor = (card?.querySelector('.ytm-badge-and-byline-item-byline,ytm-badge-and-byline-renderer,#channel-name,.ytd-channel-name,.yt-content-metadata-view-model__metadata-row,.secondary-flex-columns')?.textContent || '').trim();
        const candAuthor = cleanAuthorName(rawAuthor);
        if (isBlacklisted(id, candAuthor || rawText)) continue;
        const badgeTxt = (card?.querySelector('ytm-thumbnail-overlay-time-status-renderer,span.ytd-thumbnail-overlay-time-status-renderer,yt-thumbnail-badge-view-model,.yt-badge-shape__text,.badge-shape-wiz__text')?.textContent || '').trim();
        const durSec = parseSec(badgeTxt);
        if (durSec > 0 && (durSec < 48 || (!allowLong && durSec > 5400))) continue;
        const progEl = card?.querySelector('.thumbnail-overlay-resume-playback-progress,#progress,.ytThumbnailOverlayProgressBarHostWatchedProgressBarSegment');
        const progW = parseFloat(progEl?.style?.width || '0') || 0;
        const songSig = songSignature(candTitle, candAuthor);
        const isClone = !!(curSig && songSig && songSig === curSig);
        const isHeard = isClone || playedIds.has(id) || !!trackLedger[id] || progW >= 40;
        let score = scoreMusicCandidate({
          id, rawText, candTitle, candAuthor, order, durSec, progW, curSongTokens, curAuthor, curFormats, curIsNoise
        });
        if (inMixPanel) score = Math.max(1, score - 24);
        if (isClone) score = 1;
        byId.set(id, { id, a, title: candTitle, author: candAuthor, score, authorKey: candAuthor || id, songSig, isHeard });
        order++;
      }
      return Array.from(byId.values()).sort((x, y) => y.score - x.score);
    }

    const hasWatchCandidates = () => !!(freshPool?.length || document.querySelector('a[href*="watch?v="]'));

    // Valida si un candidato (DOM o Innertube) respeta la intención activa ('beats' | 'tropical' | 'songs').
    function matchesIntentCandidate(title, author, intent) {
      const nt = normText(title || ''), na = normText(author || '');
      if (karaokeRe.test(nt)) return false;
      const isBeat = beatRe.test(nt) || beatChannelRe.test(na);
      if (intent === 'songs') {
        if (/\b(orchestra|symphony|soundtrack|ost|philharmonic|concerto)\b/i.test(nt) && !beatChannelRe.test(na)) return true;
        return !isBeat;
      }
      if (intent === 'beats' || intent === 'tropical') {
        if (lyricsOnlyRe.test(nt)) return false;
        const meta = nt + ' ' + na;
        const okBeat = isBeat || /\b(beats?|bpm|freestyle|riddim|instrumental|pista|dub|loop|rapear|improvisar|fms)\b/i.test(meta);
        if (!okBeat) return false;
        return intent === 'tropical' ? tropicalRe.test(meta) : true;
      }
      return true;
    }

    function activateDiscoveryChip() {
      const chipRe = /\b(novedades|new to you|descubrir|discover|unwatched|no vistos|fresco|nouveaut[eé]s|novidades|neu)\b/i;
      const chips = document.querySelectorAll('chip-view-model,yt-chip-cloud-chip-renderer,ytm-chip-cloud-chip-renderer,ytmusic-chip-cloud-chip-renderer,button[role="tab"],[role="chip"]');
      for (const chip of chips) {
        const txt = (chip.textContent || chip.getAttribute('aria-label') || '').trim();
        const btn = chip.querySelector('button,a,[role="button"]') || chip;
        const selectedChip = chip.getAttribute('aria-selected') === 'true' || btn.getAttribute('aria-selected') === 'true' || chip.classList.contains('selected');
        if (!selectedChip && chipRe.test(txt)) {
          try { btn.click(); return txt; } catch (_) {}
        }
      }
      return '';
    }
  ''';
