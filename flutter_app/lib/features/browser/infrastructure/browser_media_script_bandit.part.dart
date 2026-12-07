// browser_media_script_bandit.part.dart — Bandit contextual horario, decaimiento exponencial, MMR y lista negra.
//
// QUÉ HACE:
// Añade inteligencia de sesión a `musicaTE` v4 mediante:
// 1. Decaimiento exponencial (`tau = 14 días`) sobre gustos históricos para que lo reciente pese más.
// 2. Contextual Bandit por franja horaria (`morning`, `afternoon`, `night`, `late`).
// 3. Modos MMR (`vibe` λ=0.80, `balanced` λ=0.60, `explorer` λ=0.35) y detección de fatiga de salto.
// 4. Lista negra persistente por pista o artista (`blockCurrentTrack`, `blockCurrentArtist`).
//
// CÓMO FUNCIONA:
// Persiste estructuras compactas acotadas en `localStorage` con degradación segura si el storage
// está restringido (pestañas privadas), sin timers ni trabajo en segundo plano.
//
// POR QUÉ EXISTE:
// Eleva la precisión y variedad musical a nivel profesional con 0 MB extra de APK (< 199 líneas).

part of 'browser_media_script.dart';

const String _mediaBanditScript = r'''
    const CTX_KEY = '__nanoMusicCtx_v1', MODE_KEY = '__nanoRadioMode_v1';
    const BLOCK_KEY = '__nanoMusicBlacklist_v1';
    const loadJson = (k, fb) => { try { return JSON.parse(sessionStorage.getItem(k) || '') || fb; } catch (_) { return fb; } };
    const saveJson = (k, v) => { try { sessionStorage.setItem(k, JSON.stringify(v)); } catch (_) {} };
    const loadLocal = (k, fb) => { try { return JSON.parse(localStorage.getItem(k) || '') || fb; } catch (_) { return fb; } };
    const saveLocal = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (_) {} };

    const ctxTaste = loadLocal(CTX_KEY, { morning: {}, afternoon: {}, night: {}, late: {} });
    const blacklist = loadLocal(BLOCK_KEY, { ids: [], authors: [] });
    if (!Array.isArray(blacklist.ids)) blacklist.ids = [];
    if (!Array.isArray(blacklist.authors)) blacklist.authors = [];
    let radioMode = (() => {
      try {
        const m = localStorage.getItem(MODE_KEY);
        return (m === 'vibe' || m === 'balanced' || m === 'explorer') ? m : 'balanced';
      } catch (_) { return 'balanced'; }
    })();
    let consecutiveFastSkips = 0;

    function getTimeBucket() {
      const h = new Date().getHours();
      if (h >= 6 && h < 12) return 'morning';
      if (h >= 12 && h < 18) return 'afternoon';
      if (h >= 18) return 'night';
      return 'late';
    }

    // Evalúa peso con decaimiento exponencial (tau = 336 horas / 14 días); compatible con números planos.
    function decayedWeight(entry) {
      if (typeof entry === 'number') return entry;
      if (!Array.isArray(entry) || !entry.length) return 0;
      const w = Number(entry[0]) || 0;
      const savedHr = Number(entry[1]) || 0;
      if (!savedHr) return w;
      const ageHr = Math.max(0, Math.floor(Date.now() / 3600000) - savedHr);
      return w * Math.exp(-ageHr / 336);
    }

    function bumpDecayedEntry(map, key, delta, minV, maxV) {
      if (!key) return;
      const cur = decayedWeight(map[key]);
      const next = Math.max(minV, Math.min(maxV, cur + delta));
      map[key] = [Math.round(next * 100) / 100, Math.floor(Date.now() / 3600000)];
    }

    function recordContextFeedback(tokens, delta) {
      if (!delta) return;
      const bucket = getTimeBucket();
      if (!ctxTaste[bucket]) ctxTaste[bucket] = {};
      for (const t of tokens) bumpDecayedEntry(ctxTaste[bucket], t, delta, -8, 14);
      const entries = Object.entries(ctxTaste[bucket]);
      if (entries.length > 40) {
        entries.sort((a, b) => Math.abs(decayedWeight(b[1])) - Math.abs(decayedWeight(a[1])));
        const keep = new Set(entries.slice(0, 40).map(e => e[0]));
        for (const k of Object.keys(ctxTaste[bucket])) { if (!keep.has(k)) delete ctxTaste[bucket][k]; }
      }
      saveLocal(CTX_KEY, ctxTaste);
    }

    function contextBonus(tokens) {
      const map = ctxTaste[getTimeBucket()] || {};
      let sum = 0;
      for (const t of tokens) { if (map[t]) sum += decayedWeight(map[t]); }
      return Math.max(-10, Math.min(14, sum));
    }

    function updateSkipVelocity(pos, ratio, wasManualSkip) {
      if (wasManualSkip && pos > 0.4 && pos < 15 && ratio < 0.15) {
        consecutiveFastSkips = Math.min(5, consecutiveFastSkips + 1);
      } else if (pos >= 35 || ratio >= 0.45) {
        consecutiveFastSkips = 0;
      }
    }

    // Parámetros MMR efectivos según modo elegido y fatiga de salto instantánea.
    function getEffectiveMmr() {
      const fatigue = consecutiveFastSkips >= 2;
      if (radioMode === 'explorer' || fatigue) {
        return { mode: radioMode, fatigue, tasteMul: 0.72, freshBonus: 22, authorPen: 34, topK: 12 };
      }
      if (radioMode === 'vibe') {
        return { mode: 'vibe', fatigue: false, tasteMul: 1.25, freshBonus: 8, authorPen: 16, topK: 6 };
      }
      return { mode: 'balanced', fatigue: false, tasteMul: 1.0, freshBonus: 12, authorPen: 24, topK: 8 };
    }

    function setRadioMode(mode) {
      if (mode !== 'vibe' && mode !== 'balanced' && mode !== 'explorer') return radioMode;
      radioMode = mode;
      consecutiveFastSkips = 0;
      try { localStorage.setItem(MODE_KEY, mode); } catch (_) {}
      return radioMode;
    }

    function getRadioMode() { return radioMode; }

    function isBlacklisted(videoId, authorText) {
      if (videoId && blacklist.ids.includes(videoId)) return true;
      const normAuth = normText(authorText || '').trim();
      if (!normAuth) return false;
      return blacklist.authors.some(a => a && (normAuth.includes(a) || a.includes(normAuth)));
    }

    function blockCurrentTrack() {
      const id = extractVideoId(location.href);
      if (id && !blacklist.ids.includes(id)) {
        blacklist.ids.push(id);
        while (blacklist.ids.length > 150) blacklist.ids.shift();
        saveLocal(BLOCK_KEY, blacklist);
      }
      consecutiveFastSkips = Math.min(5, consecutiveFastSkips + 1);
      return nextRandom(true);
    }

    function blockCurrentArtist() {
      const meta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
      const auth = normText(meta.artist || '').trim();
      if (auth && auth !== 'youtube.com' && !blacklist.authors.includes(auth)) {
        blacklist.authors.push(auth);
        while (blacklist.authors.length > 80) blacklist.authors.shift();
        saveLocal(BLOCK_KEY, blacklist);
      }
      return blockCurrentTrack();
    }
  ''';
