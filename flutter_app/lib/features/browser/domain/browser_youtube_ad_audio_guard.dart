/// Mantiene silencio durante toda la tanda aunque YouTube reutilice el vídeo
/// y vuelva a escribir muted/volume. Conserva el ajuste previo del contenido.
abstract final class BrowserYouTubeAdAudioGuard {
  /// Limita el silencio al vídeo del anuncio y restaura su estado anterior.
  static const String factory = r'''
function(isAdMedia) {
  const proto = HTMLMediaElement.prototype;
  const muted = Object.getOwnPropertyDescriptor(proto, 'muted');
  const volume = Object.getOwnPropertyDescriptor(proto, 'volume');
  const play = proto.play;
  const saved = new WeakMap(), clean = new WeakMap(), active = new Set();
  const readVolume = v => volume?.get?.call(v) ?? 1;
  // En iOS el volumen puede estar controlado únicamente por el dispositivo.
  function writeVolume(v, value) { try { volume?.set?.call(v, value); } catch (_) {} }
  function snapshot(v) {
    return { muted: muted.get.call(v), volume: readVolume(v) };
  }
  function hold(v) {
    if (!saved.has(v)) saved.set(v, clean.get(v) || snapshot(v));
    active.add(v);
    if (!muted.get.call(v)) muted.set.call(v, true);
    if (readVolume(v) !== 0) writeVolume(v, 0);
  }
  function release(v) {
    const state = saved.get(v);
    if (state) {
      saved.delete(v); active.delete(v);
      writeVolume(v, state.volume);
      muted.set.call(v, state.muted);
    }
    clean.set(v, snapshot(v));
  }
  function enforce(v) {
    if (isAdMedia(v)) hold(v); else release(v);
  }
  function mutedSet(value) {
    if (isAdMedia(this)) hold(this);
    else { release(this); muted.set.call(this, value); clean.set(this, snapshot(this)); }
  }
  function volumeSet(value) {
    if (isAdMedia(this)) hold(this);
    else { release(this); volume.set.call(this, value); clean.set(this, snapshot(this)); }
  }
  function guardedPlay() {
    enforce(this);
    return play.apply(this, arguments);
  }
  // Los setters son síncronos: un intento de unmute no abre una ventana audible.
  try {
    Object.defineProperty(proto, 'muted', { ...muted, set: mutedSet });
    if (volume?.set) Object.defineProperty(proto, 'volume', { ...volume, set: volumeSet });
    proto.play = guardedPlay;
  } catch (_) { /* La vigilancia de eventos mantiene el respaldo. */ }
  return {
    enforce,
    refresh(player) {
      // Un anuncio retirado no debe seguir sonando ni retener su nodo en la SPA.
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
