/// Mantiene silencio durante toda la tanda aunque YouTube reutilice el vídeo
/// y vuelva a escribir muted/volume. Conserva el ajuste previo del contenido.
abstract final class BrowserYouTubeAdAudioGuard {
  /// Recibe la detección del controlador; no silencia medios fuera de anuncios.
  static const String factory = r'''
function(isAd) {
  const proto = HTMLMediaElement.prototype;
  const muted = Object.getOwnPropertyDescriptor(proto, 'muted');
  const volume = Object.getOwnPropertyDescriptor(proto, 'volume');
  const play = proto.play;
  const saved = new WeakMap(), clean = new WeakMap(), active = new Set();
  function snapshot(v) {
    return { muted: muted.get.call(v), volume: volume.get.call(v) };
  }
  function hold(v) {
    if (!saved.has(v)) saved.set(v, clean.get(v) || snapshot(v));
    active.add(v);
    if (!muted.get.call(v)) muted.set.call(v, true);
    if (volume.get.call(v) !== 0) volume.set.call(v, 0);
  }
  function release(v) {
    const state = saved.get(v);
    if (state) {
      saved.delete(v); active.delete(v);
      volume.set.call(v, state.volume);
      muted.set.call(v, state.muted);
    }
    clean.set(v, snapshot(v));
  }
  function enforce(v) {
    if (isAd()) hold(v); else release(v);
  }
  function mutedSet(value) {
    if (isAd()) hold(this);
    else { release(this); muted.set.call(this, value); clean.set(this, snapshot(this)); }
  }
  function volumeSet(value) {
    if (isAd()) hold(this);
    else { release(this); volume.set.call(this, value); clean.set(this, snapshot(this)); }
  }
  function guardedPlay() {
    enforce(this);
    return play.apply(this, arguments);
  }
  // Los setters son síncronos: un intento de unmute no abre una ventana audible.
  try {
    Object.defineProperty(proto, 'muted', { ...muted, set: mutedSet });
    Object.defineProperty(proto, 'volume', { ...volume, set: volumeSet });
    proto.play = guardedPlay;
  } catch (_) { /* La vigilancia de eventos mantiene el respaldo. */ }
  return {
    enforce,
    refresh() {
      // Un anuncio retirado no debe seguir sonando ni retener su nodo en la SPA.
      for (const v of active) if (!v.isConnected) { v.pause(); release(v); }
      document.querySelectorAll('video,audio').forEach(enforce);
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
