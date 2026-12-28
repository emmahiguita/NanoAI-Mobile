// browser_audio_playlist_controller.dart — Controlador único Media3 para la playlist de Descargas.
//
// QUÉ HACE:
// Gestiona reproducción inline de audio local (descargas MP3/M4A + MediaStore + caché offline) con
// cola dinámica (`enqueueNext`), salto `±10s`, velocidad (`0.75x`–`2.0x`), temporizador de sueño,
// aleatorio, repetición (`off`/`all`/`one`), progreso en vivo y auto-avance.
//
// CÓMO FUNCIONA:
// Se suscribe una sola vez a [NanoAudioCoreBridge.stateStream()] y delega estado/filtros a
// `browser_audio_player_state.dart`. Libera determinísticamente el `Timer` y `StreamSubscription`.
//
// POR QUÉ EXISTE:
// Reutiliza Media3 nativo como fuente única de verdad sin duplicar reproductores (< 199L, SRP).
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/browser_audio_track.dart';
import '../infrastructure/nano_audio_core_bridge.dart';
import 'browser_audio_player_state.dart';
import 'browser_offline_music_cache.dart';

export 'browser_audio_player_state.dart';

/// Singleton reactivo que controla Media3 para las pistas descargadas y cacheadas.
abstract final class BrowserAudioPlaylistController {
  static final ValueNotifier<BrowserAudioPlayerState> state =
      ValueNotifier<BrowserAudioPlayerState>(const BrowserAudioPlayerState());

  static final Random _rng = Random();
  static StreamSubscription<Map<String, dynamic>>? _sub;
  static Timer? _sleepTimer;
  static bool _handledEnd = false;

  static bool get hasActiveTrack => state.value.hasTrack;

  /// Reproduce [tracks] desde [index] (o alterna pausa si ya es la pista activa).
  static Future<void> playQueue(List<BrowserAudioTrack> tracks, int index) async {
    if (tracks.isEmpty) return;
    final safeIdx = index.clamp(0, tracks.length - 1);
    if (state.value.current?.id == tracks[safeIdx].id) {
      await togglePlayPause();
      return;
    }
    state.value = state.value.copyWith(queue: List.unmodifiable(tracks));
    await _startAt(safeIdx);
  }

  /// Salta directamente a una posición [index] de la cola activa.
  static Future<void> jumpToIndex(int index) async {
    if (index >= 0 && index < state.value.queue.length) await _startAt(index);
  }
  static void reorderQueue(int oldIndex, int newIndex) =>
      state.value = reorderAudioQueue(state.value, oldIndex, newIndex);

  /// Inserta [track] justo después de la pista actual ("Reproducir siguiente").
  static Future<void> enqueueNext(BrowserAudioTrack track) async {
    final s = state.value;
    if (!s.hasTrack) {
      await playQueue([track], 0);
      return;
    }
    final nextQueue = [...s.queue]..removeWhere((t) => t.id == track.id);
    final curIdx = nextQueue.indexWhere((t) => t.id == s.current!.id);
    if (curIdx < 0) return;
    nextQueue.insert(curIdx + 1, track);
    state.value = s.copyWith(queue: List.unmodifiable(nextQueue), currentIndex: curIdx);
  }

  /// Sincroniza la cola sin interrumpir la canción actual si sigue presente.
  static void syncQueue(List<BrowserAudioTrack> tracks) {
    final cur = state.value.current;
    if (cur == null) return;
    final nextIdx = tracks.indexWhere((t) => t.id == cur.id);
    if (nextIdx >= 0) state.value = state.value.copyWith(queue: List.unmodifiable(tracks), currentIndex: nextIdx);
  }

  static Future<void> togglePlayPause() async {
    final s = state.value;
    if (!s.hasTrack) return;
    try {
      if (s.playing) {
        await NanoAudioCoreBridge.pause();
        state.value = s.copyWith(playing: false);
      } else if (_handledEnd) {
        await _startAt(s.currentIndex);
      } else {
        await NanoAudioCoreBridge.resume();
        state.value = s.copyWith(playing: true);
      }
    } catch (_) {}
  }

  static Future<void> seek(Duration target) async {
    final s = state.value;
    if (!s.hasTrack) return;
    final maxMs = s.duration.inMilliseconds;
    final clamped = Duration(milliseconds: maxMs > 0 ? target.inMilliseconds.clamp(0, maxMs) : max(0, target.inMilliseconds));
    _handledEnd = false;
    state.value = s.copyWith(position: clamped);
    try { await NanoAudioCoreBridge.seek(clamped); } catch (_) {}
  }

  static Future<void> skipBy(Duration delta) => seek(state.value.position + delta);

  static Future<void> next({bool autoAdvance = false}) async {
    final s = state.value;
    if (autoAdvance && s.sleepAfterTrack) {
      await stop();
      return;
    }
    final idx = resolveNextAudioIndex(s, autoAdvance: autoAdvance, rng: _rng);
    if (idx < 0) { state.value = s.copyWith(playing: false, position: s.duration); return; }
    await _startAt(idx);
  }

  static Future<void> previous() async {
    final s = state.value;
    if (s.queue.isEmpty) return;
    if (s.position.inSeconds > 3) { await seek(Duration.zero); return; }
    await _startAt(s.currentIndex <= 0 ? s.queue.length - 1 : s.currentIndex - 1);
  }

  static Future<void> setSpeed(double speed) async {
    final safe = speed.clamp(0.5, 2.5);
    state.value = state.value.copyWith(speed: safe);
    try { await NanoAudioCoreBridge.setSpeed(safe); } catch (_) {}
  }

  /// Activa el temporizador de sueño (por duración o al finalizar la pista actual).
  static void setSleepTimer(Duration? duration, {bool afterCurrentTrack = false}) {
    _sleepTimer?.cancel(); _sleepTimer = null;
    if (afterCurrentTrack) { state.value = state.value.copyWith(clearSleep: true, sleepAfterTrack: true); return; }
    if (duration == null) { state.value = state.value.copyWith(clearSleep: true); return; }
    state.value = state.value.copyWith(sleepTimerEnd: DateTime.now().add(duration), sleepAfterTrack: false);
    _sleepTimer = Timer(duration, () => unawaited(stop()));
  }

  static Future<void> stop() async {
    _sleepTimer?.cancel(); _sleepTimer = null; _handledEnd = false;
    final sub = _sub; _sub = null;
    state.value = BrowserAudioPlayerState(shuffle: state.value.shuffle, repeatMode: state.value.repeatMode, speed: state.value.speed);
    BrowserOfflineMusicCache.offlineNowPlaying.value = null;
    try { await sub?.cancel(); await NanoAudioCoreBridge.stop(); } catch (_) {}
  }

  static void toggleShuffle() => state.value = state.value.copyWith(shuffle: !state.value.shuffle);

  static void cycleRepeatMode() => state.value = state.value.copyWith(
    repeatMode: BrowserRepeatMode.values[(state.value.repeatMode.index + 1) % BrowserRepeatMode.values.length],
  );

  static Future<void> removeTrack(String trackId) async {
    final s = state.value;
    final idx = s.queue.indexWhere((t) => t.id == trackId);
    if (idx < 0) return;
    final updated = [...s.queue]..removeAt(idx);
    if (idx == s.currentIndex) {
      if (updated.isEmpty) { await stop(); return; }
      state.value = s.copyWith(queue: List.unmodifiable(updated));
      await _startAt(idx.clamp(0, updated.length - 1)); return;
    }
    state.value = s.copyWith(queue: List.unmodifiable(updated), currentIndex: idx < s.currentIndex ? s.currentIndex - 1 : s.currentIndex);
  }

  static Future<void> _startAt(int idx) async {
    final s = state.value;
    if (idx < 0 || idx >= s.queue.length) return;
    _sub ??= NanoAudioCoreBridge.stateStream().listen(_onPlayerEvent, onError: (_) {});
    _handledEnd = false;
    final track = s.queue[idx];
    BrowserOfflineMusicCache.offlineNowPlaying.value = null;
    state.value = s.copyWith(currentIndex: idx, playing: true, buffering: true, position: Duration.zero, duration: Duration.zero, clearError: true);
    try {
      await NanoAudioCoreBridge.playAuthorized(track.uri, mode: NanoAudioDataMode.high);
      if (s.speed != 1.0) await NanoAudioCoreBridge.setSpeed(s.speed);
    } catch (_) {
      state.value = state.value.copyWith(playing: false, buffering: false, error: 'No se pudo reproducir "${track.title}"');
    }
  }

  static void _onPlayerEvent(Map<String, dynamic> event) {
    final s = state.value;
    if (!s.hasTrack) return;
    final ps = (event['playbackState'] as num?)?.toInt() ?? 0;
    final ended = ps == 4 || event['state']?.toString() == 'ended';
    state.value = applyNativeAudioEvent(s, event);
    if (ended && !_handledEnd) { _handledEnd = true; unawaited(next(autoAdvance: true)); }
    else if (!ended && ps == 3) { _handledEnd = false; }
  }

  static Future<void> dispose() async {
    _sleepTimer?.cancel(); _sleepTimer = null;
    await _sub?.cancel(); _sub = null;
  }
}
