// browser_youtube_ad_audio_guard.dart — Guardia síncrona de silencio exclusivo para anuncios YouTube.
//
// QUÉ HACE:
// Silencia cualquier `<video>`/`<audio>` mientras pertenezca a una tanda publicitaria (`isAdMedia`)
// y restaura de forma determinista el volumen y desmuteo real al comenzar la canción principal.
//
// CÓMO FUNCIONA:
// - Si un anuncio pre-roll arranca con `muted == true` antes de registrar contenido limpio, usa
//   `{ muted: false, volume: 1 }` como estado objetivo por defecto para no dejar muda la canción.
// - Si YouTube escribe `muted = false` o `volume > 0` durante la salida del anuncio, actualiza el
//   estado guardado en `saved` manteniendo silenciado el anuncio hasta que `isAdMedia` pase a `false`.
//
// POR QUÉ EXISTE:
// Evita que la reutilización del mismo nodo `<video>` tras un anuncio deje la canción en silencio
// o provoque tormentas de `requestAudioFocus()` (< 199 líneas).
library;

abstract final class BrowserYouTubeAdAudioGuard {
  /// Construye la factoría JS que aísla el silencio al anuncio y restaura el audio musical.
  static const String factory = r'''
function(isAdMedia) {
  const proto = HTMLMediaElement.prototype;
  const muted = Object.getOwnPropertyDescriptor(proto, 'muted');
  const volume = Object.getOwnPropertyDescriptor(proto, 'volume');
  const play = proto.play;
  const saved = new WeakMap(), clean = new WeakMap(), active = new Set();
  const readVolume = v => volume?.get?.call(v) ?? 1;
  function writeVolume(v, value) { try { volume?.set?.call(v, value); } catch (_) {} }
  function snapshot(v) {
    return { muted: !!muted?.get?.call(v), volume: readVolume(v) };
  }
  function defaultCleanState(v) {
    const prev = clean.get(v);
    if (prev) return { muted: prev.muted, volume: prev.volume > 0 ? prev.volume : 1 };
    const snap = snapshot(v);
    return { muted: false, volume: snap.volume > 0 ? snap.volume : 1 };
  }
  function hold(v) {
    if (!saved.has(v)) saved.set(v, defaultCleanState(v));
    active.add(v);
    if (!muted.get.call(v)) muted.set.call(v, true);
    if (readVolume(v) !== 0) writeVolume(v, 0);
  }
  function release(v) {
    const state = saved.get(v);
    if (state) {
      saved.delete(v);
      active.delete(v);
      writeVolume(v, state.volume > 0 ? state.volume : 1);
      muted.set.call(v, !!state.muted);
    }
    if (!isAdMedia(v)) clean.set(v, snapshot(v));
  }
  function enforce(v) {
    if (isAdMedia(v)) hold(v); else release(v);
  }
  function mutedSet(value) {
    if (isAdMedia(this)) {
      hold(this);
      const st = saved.get(this);
      if (st && !value) st.muted = false;
    } else {
      release(this);
      muted.set.call(this, value);
      clean.set(this, snapshot(this));
    }
  }
  function volumeSet(value) {
    if (isAdMedia(this)) {
      hold(this);
      const st = saved.get(this);
      if (st && Number(value) > 0) st.volume = Number(value);
    } else {
      release(this);
      volume.set.call(this, value);
      clean.set(this, snapshot(this));
    }
  }
  function guardedPlay() {
    enforce(this);
    return play.apply(this, arguments);
  }
  try {
    Object.defineProperty(proto, 'muted', { ...muted, set: mutedSet });
    if (volume?.set) Object.defineProperty(proto, 'volume', { ...volume, set: volumeSet });
    proto.play = guardedPlay;
  } catch (_) {}
  return {
    enforce,
    refresh(player) {
      for (const v of active) {
        if (!v.isConnected) { v.pause(); release(v); }
        else if (!player?.contains(v)) release(v);
      }
      player?.querySelectorAll('video,audio').forEach(enforce);
    },
    stop() {
      for (const v of active) { v.pause(); release(v); }
      if (Object.getOwnPropertyDescriptor(proto, 'muted')?.set === mutedSet)
        Object.defineProperty(proto, 'muted', muted);
      if (Object.getOwnPropertyDescriptor(proto, 'volume')?.set === volumeSet)
        Object.defineProperty(proto, 'volume', volume);
      if (proto.play === guardedPlay) proto.play = play;
    }
  };
}
''';
}
