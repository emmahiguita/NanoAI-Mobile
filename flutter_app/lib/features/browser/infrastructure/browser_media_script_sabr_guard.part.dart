// browser_media_script_sabr_guard.part.dart — Auto-rescate ante bucle SABR/BotGuard en YouTube.
//
// QUÉ HACE:
// Detecta cuando YouTube queda atascado en bucle SABR (`STREAM_PROTECTION_STATUS=3`:
// `!paused`, `readyState <= 1` y `buffered.length === 0` durante >= 12 s) y renueva la sesión
// recargando la URL exactamente en el segundo actual (`&t=...s`).
//
// CÓMO FUNCIONA:
// Evalúa cada 4 s únicamente en `/watch` de YouTube con red activa y aplica un cooldown de
// 45 s en `sessionStorage` (`__nanoSabrRescueAt`) para impedir bucles de recarga si no hay red.
//
// POR QUÉ EXISTE:
// Evita silencios indefinidos en modo escritorio cuando expira el token SABR sin cerrar la pestaña.

part of 'browser_media_script.dart';

const String _mediaSabrGuardScript = r'''
    (function installSabrStallGuard() {
      if (!/(^|\.)youtube\.com$/.test(location.hostname)) return;
      const KEY = '__nanoSabrRescueAt';
      let stallSince = 0;
      const tick = () => {
        if (!location.pathname.startsWith('/watch') || !navigator.onLine || userPaused || isAdPlaying()) {
          stallSince = 0;
          return;
        }
        const v = selectedVideo();
        const dead = !!(v && !v.paused && !v.ended && v.readyState <= 1 && (!v.buffered || v.buffered.length === 0));
        if (!dead) { stallSince = 0; return; }
        const now = Date.now();
        if (!stallSince) { stallSince = now; return; }
        if (now - stallSince < 12000) return;
        let last = 0;
        try { last = Number(sessionStorage.getItem(KEY) || 0); } catch (_) {}
        if (now - last < 45000) return;
        try { sessionStorage.setItem(KEY, String(now)); } catch (_) {}
        stallSince = 0;
        try {
          const u = new URL(location.href);
          const sec = Math.floor(Number.isFinite(v.currentTime) ? v.currentTime : 0);
          if (sec >= 2) u.searchParams.set('t', sec + 's');
          location.replace(u.toString());
        } catch (_) { location.reload(); }
      };
      const sabrTimer = setInterval(tick, 4000);
      window.addEventListener('pagehide', () => clearInterval(sabrTimer), { once: true });
    })();
''';
