// browser_media_script_taste.part.dart — Perfil de gustos con decaimiento y bloqueo anti-bucle.
//
// QUÉ HACE:
// Modela en `localStorage` los gustos reales del usuario (tokens y canales con decaimiento
// exponencial) junto con el libro mayor de pistas reproducidas (`__nanoTrackLedger_v2`) para
// puntuar candidatos impidiendo que canciones ya escuchadas eclipsen la música nueva.
//
// CÓMO FUNCIONA:
// - Integra `decayedWeight`, `contextBonus` y `getEffectiveMmr()` de `browser_media_script_bandit`.
// - Anula cualquier bono positivo `learned` si la pista ya fue reproducida o vista (`>= 40 %`).
//
// POR QUÉ EXISTE:
// Mantiene fidelidad al gusto personal rompiendo el bucle "rich-get-richer" (< 199 líneas físicas).

part of 'browser_media_script.dart';

const String _mediaTasteScript = r'''
    const TASTE_KEY = '__nanoMusicTaste_v3', AUTHORS_KEY = '__nanoRecentAuthors_v2';
    const LEDGER_KEY = '__nanoTrackLedger_v2', PLAYED_KEY = '__nanoPlayedIds_v1';
    const taste = loadLocal(TASTE_KEY, { tokens: {}, authors: {}, beatTokens: {}, beatAuthors: {} });
    if (!taste.beatTokens) taste.beatTokens = {};
    if (!taste.beatAuthors) taste.beatAuthors = {};
    const recentAuthors = loadLocal(AUTHORS_KEY, []);
    const trackLedger = loadLocal(LEDGER_KEY, {});
    const playedIds = new Set(loadJson(PLAYED_KEY, []));
    let lastLedgerRecordedId = '', lastFeedbackId = '';

    function pruneMap(obj, maxKeys, byLedger = false) {
      const entries = Object.entries(obj || {});
      if (entries.length <= maxKeys) return;
      entries.sort((a, b) => byLedger
        ? ((b[1]?.[1] || 0) - (a[1]?.[1] || 0))
        : (Math.abs(decayedWeight(b[1])) - Math.abs(decayedWeight(a[1]))));
      const keep = new Set(entries.slice(0, maxKeys).map(e => e[0]));
      for (const k of Object.keys(obj)) { if (!keep.has(k)) delete obj[k]; }
    }

    function rememberTrackPlay(videoId) {
      if (!videoId || videoId === lastLedgerRecordedId) return;
      lastLedgerRecordedId = videoId;
      const nowMin = Math.floor(Date.now() / 60000);
      const prev = Array.isArray(trackLedger[videoId]) ? trackLedger[videoId] : [0, 0];
      trackLedger[videoId] = [Math.min(20, (prev[0] || 0) + 1), nowMin];
      pruneMap(trackLedger, 260, true);
      saveLocal(LEDGER_KEY, trackLedger);
    }

    function computeLedgerDelta(videoId, freshBonus) {
      const entry = videoId ? trackLedger[videoId] : null;
      if (!Array.isArray(entry)) return freshBonus;
      const count = entry[0] || 1;
      const ageMin = Math.max(0, Math.floor(Date.now() / 60000) - (entry[1] || 0));
      const recencyPen = ageMin < 240 ? 85 : (ageMin < 1440 ? 58 : (ageMin < 10080 ? 34 : 14));
      return -(recencyPen + Math.min(28, (count - 1) * 9));
    }

    function recordTrackFeedback(meta, currentTime, duration, wasManualSkip) {
      if (!meta || !meta.title) return;
      const vid = extractVideoId(location.href);
      const dur = Number.isFinite(duration) && duration > 0 ? duration : 0;
      const pos = Number.isFinite(currentTime) && currentTime > 0 ? currentTime : 0;
      const ratio = dur > 0 ? (pos / dur) : 0;
      updateSkipVelocity(pos, ratio, wasManualSkip);

      let deltaTok = 0, deltaAuth = 0;
      if (wasManualSkip && pos > 0.5 && pos < 18 && ratio < 0.18) {
        deltaTok = -1.2; deltaAuth = -3;
      } else if ((!wasManualSkip && pos >= 40) || ratio >= 0.55 || pos >= 90) {
        if (vid && vid === lastFeedbackId) return;
        deltaTok = 1.6; deltaAuth = 2.4;
      }
      if (!deltaTok && !deltaAuth) return;
      if (vid && (deltaTok > 0 || deltaAuth > 0)) lastFeedbackId = vid;
      const auth = cleanAuthorName(meta.artist);
      const isBeatTrack = beatRe.test(normText(meta.title || '')) || beatChannelRe.test(normText(meta.artist || ''));
      const tokMap = isBeatTrack ? taste.beatTokens : taste.tokens;
      const authMap = isBeatTrack ? taste.beatAuthors : taste.authors;
      if (auth && auth !== 'youtube.com') bumpDecayedEntry(authMap, auth, deltaAuth, -12, 16);
      const authToks = extractMusicTokens(auth);
      const toks = Array.from(extractMusicTokens(meta.title)).filter(t => !authToks.has(t));
      for (const tok of toks) bumpDecayedEntry(tokMap, tok, deltaTok, -10, 14);
      recordContextFeedback(toks, deltaTok);
      pruneMap(tokMap, 72);
      pruneMap(authMap, 42);
      saveLocal(TASTE_KEY, taste);
    }

    function rememberAuthor(author) {
      const norm = cleanAuthorName(author);
      if (!norm || norm === 'youtube.com') return;
      const idx = recentAuthors.indexOf(norm);
      if (idx !== -1) recentAuthors.splice(idx, 1);
      recentAuthors.push(norm);
      while (recentAuthors.length > 12) recentAuthors.shift();
      saveLocal(AUTHORS_KEY, recentAuthors);
    }

    function getTasteSnapshot(intentOverride) {
      const topOf = (map, n) => Object.entries(map || {})
        .map(([k, v]) => [k, decayedWeight(v)])
        .filter(([, w]) => w > 0.35)
        .sort((a, b) => b[1] - a[1])
        .slice(0, n)
        .map(([k]) => k);
      const curMeta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      const curTitle = (curMeta.title || '').trim();
      const curArtist = cleanAuthorName(curMeta.artist);
      const intent = intentOverride || getActiveIntent(curTitle, curArtist);
      const useBeats = intent === 'beats' || intent === 'tropical';
      const tokMap = useBeats ? taste.beatTokens : taste.tokens;
      const authMap = useBeats ? taste.beatAuthors : taste.authors;
      return {
        title: curTitle,
        artist: curArtist,
        currentArtist: curArtist,
        tokens: topOf(tokMap, 8),
        authors: topOf(authMap, 6).filter(a => !isBlacklisted('', a) && (useBeats || !beatChannelRe.test(a))),
        radioMode,
        bucket: getTimeBucket(),
        trackedCount: Object.keys(trackLedger).length
      };
    }

    function scoreMusicCandidate(opts) {
      const { id, rawText, candTitle, candAuthor, order, durSec, progW, curSongTokens, curAuthor, curFormats, curIsNoise } = opts;
      const mmr = getEffectiveMmr();
      const norm = normText(rawText);
      const normCandAuth = cleanAuthorName(candAuthor);
      const titleTokens = extractMusicTokens(candTitle || rawText);
      const isHeard = !!(playedIds.has(id) || trackLedger[id] || progW >= 40);
      let score = Math.max(8, 18 - order * 0.35);
      if (durSec >= 95 && durSec <= 480) score += 7;

      score += computeLedgerDelta(id, mmr.freshBonus);
      if (progW >= 75) score -= 68;
      else if (progW >= 35) score -= 38;

      if (curSongTokens && curSongTokens.size) {
        let shared = 0;
        for (const t of curSongTokens) { if (titleTokens.has(t)) shared++; }
        const ratio = shared / curSongTokens.size;
        if (curSongTokens.size >= 2 && ratio >= 0.62) score -= 52;
        else if (!isHeard && shared > 0) score += Math.min(14, shared * 7);
      }

      if (!isHeard && curFormats && curFormats.size) {
        const candFormats = extractFormats(rawText);
        let fmtHits = 0;
        for (const f of curFormats) { if (candFormats.has(f)) fmtHits++; }
        score += Math.min(12, fmtHits * 6);
      }

      const activeIntent = getActiveIntent(candTitle || '', curAuthor || '');
      const useBeats = freshFilterMode === 'beats' || freshFilterMode === 'tropical' || (freshFilterMode === 'auto' && activeIntent === 'beats');
      const tokSrc = useBeats ? taste.beatTokens : taste.tokens;
      const authSrc = useBeats ? taste.beatAuthors : taste.authors;
      let learned = contextBonus(titleTokens);
      for (const t of titleTokens) { if (tokSrc[t]) learned += decayedWeight(tokSrc[t]); }
      for (const [auth, rawW] of Object.entries(authSrc || {})) {
        const w = decayedWeight(rawW);
        if (auth && Math.abs(w) > 0.2 && ((normCandAuth && normCandAuth.includes(auth)) || norm.includes(auth))) {
          learned += w; break;
        }
      }
      if (!isHeard || learned < 0) {
        score += Math.max(-22, Math.min(26, learned * mmr.tasteMul));
      }

      const matchesAuthor = a => a && ((normCandAuth && (normCandAuth.includes(a) || a.includes(normCandAuth))) || norm.includes(a));
      let repeatedAuthor = false;
      if (curAuthor && matchesAuthor(curAuthor)) {
        score -= mmr.authorPen;
        repeatedAuthor = true;
      } else {
        const len = recentAuthors.length;
        for (let i = len - 1; i >= 0; i--) {
          if (matchesAuthor(recentAuthors[i])) {
            score -= (len - 1 - i) < 4 ? (mmr.authorPen + 4) : Math.round(mmr.authorPen * 0.55);
            repeatedAuthor = true;
            break;
          }
        }
      }
      if (!repeatedAuthor && !isHeard && learned >= 2.0) score += 15;
      if (!curIsNoise && noiseRe.test(norm)) score -= (window.__nanoYouTubeMusicMode ? 55 : 38);
      return Math.max(1, Math.round(score));
    }
  ''';
