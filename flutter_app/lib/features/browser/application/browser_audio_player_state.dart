// browser_audio_player_state.dart — Estado, cola, filtros y sincronización MediaStore.
//
// QUÉ HACE:
// Define [BrowserAudioPlayerState] (con velocidad y temporizador de sueño), helpers puros para
// navegación/filtrado/ordenamiento y [buildUnifiedBrowserAudioTracks] uniendo 3 fuentes reales:
// descargas verificadas, `MediaStore` (`Music/NanoAI`) y caché offline (0 datos).
//
// CÓMO FUNCIONA:
// Deduplica pistas por URI y nombre normalizado, priorizando registros que traen duración y
// artista reales de `MediaStore`.
//
// POR QUÉ EXISTE:
// Mantiene `browser_audio_playlist_controller.dart` enfocado y por debajo de 200 líneas (SRP).
library;

import 'dart:math';

import '../domain/browser_audio_track.dart';
export 'browser_audio_library_loader.dart';

/// Instantánea inmutable del reproductor de audio integrado en Descargas.
final class BrowserAudioPlayerState {
  const BrowserAudioPlayerState({
    this.queue = const [],
    this.currentIndex = -1,
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.shuffle = false,
    this.repeatMode = BrowserRepeatMode.all,
    this.speed = 1.0,
    this.sleepTimerEnd,
    this.sleepAfterTrack = false,
    this.error,
  });

  final List<BrowserAudioTrack> queue;
  final int currentIndex;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final bool shuffle;
  final BrowserRepeatMode repeatMode;
  final double speed;
  final DateTime? sleepTimerEnd;
  final bool sleepAfterTrack;
  final String? error;

  BrowserAudioTrack? get current =>
      currentIndex >= 0 && currentIndex < queue.length ? queue[currentIndex] : null;
  bool get hasTrack => current != null;
  bool get isSleepActive => sleepTimerEnd != null || sleepAfterTrack;

  BrowserAudioPlayerState copyWith({
    List<BrowserAudioTrack>? queue,
    int? currentIndex,
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    bool? shuffle,
    BrowserRepeatMode? repeatMode,
    double? speed,
    DateTime? sleepTimerEnd,
    bool clearSleep = false,
    bool? sleepAfterTrack,
    String? error,
    bool clearError = false,
  }) => BrowserAudioPlayerState(
    queue: queue ?? this.queue,
    currentIndex: currentIndex ?? this.currentIndex,
    playing: playing ?? this.playing,
    buffering: buffering ?? this.buffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    shuffle: shuffle ?? this.shuffle,
    repeatMode: repeatMode ?? this.repeatMode,
    speed: speed ?? this.speed,
    sleepTimerEnd: clearSleep ? null : (sleepTimerEnd ?? this.sleepTimerEnd),
    sleepAfterTrack: clearSleep ? false : (sleepAfterTrack ?? this.sleepAfterTrack),
    error: clearError ? null : (error ?? this.error),
  );
}

/// Resuelve el índice siguiente respetando `shuffle` y `repeatMode` (`-1` si debe detenerse).
int resolveNextAudioIndex(BrowserAudioPlayerState s, {required bool autoAdvance, required Random rng}) {
  if (s.queue.isEmpty) return -1;
  if (autoAdvance && s.repeatMode == BrowserRepeatMode.one && s.currentIndex >= 0) return s.currentIndex;
  if (s.shuffle && s.queue.length > 1) {
    var pick = rng.nextInt(s.queue.length);
    if (pick == s.currentIndex) pick = (pick + 1) % s.queue.length;
    return pick;
  }
  final nextIdx = s.currentIndex + 1;
  if (nextIdx >= s.queue.length) return (s.repeatMode == BrowserRepeatMode.all || !autoAdvance) ? 0 : -1;
  return nextIdx;
}

/// Aplica un evento nativo de `NanoAudioCoreBridge` sobre el estado actual.
BrowserAudioPlayerState applyNativeAudioEvent(BrowserAudioPlayerState s, Map<String, dynamic> event) {
  final ps = (event['playbackState'] as num?)?.toInt() ?? 0;
  final label = event['state']?.toString() ?? '';
  final ended = ps == 4 || label == 'ended';
  final posMs = (event['positionMs'] as num?)?.toInt();
  final durMs = (event['durationMs'] as num?)?.toInt();
  final speed = (event['speed'] as num?)?.toDouble();
  final err = event['error']?.toString();
  return s.copyWith(
    playing: ended ? false : event['playing'] == true,
    buffering: ps == 2 || label == 'buffering',
    position: posMs != null ? Duration(milliseconds: max(0, posMs)) : s.position,
    duration: durMs != null && durMs > 0 ? Duration(milliseconds: durMs) : s.duration,
    speed: speed != null && speed >= 0.5 && speed <= 2.5 ? speed : s.speed,
    error: err != null && err.isNotEmpty ? 'Error nativo: $err' : s.error,
  );
}

/// Filtra y ordena la lista musical según búsqueda, origen y criterio elegido.
List<BrowserAudioTrack> filterAndSortAudioTracks({
  required List<BrowserAudioTrack> tracks,
  required String query,
  required BrowserAudioFilter filter,
  required BrowserAudioSort sort,
}) {
  final q = query.trim().toLowerCase();
  final filtered = tracks.where((t) {
    if (filter == BrowserAudioFilter.downloaded && t.isOfflineCache) return false;
    if (filter == BrowserAudioFilter.offline && !t.isOfflineCache) return false;
    return q.isEmpty || t.searchKey.contains(q);
  }).toList();
  switch (sort) {
    case BrowserAudioSort.titleAsc:
      filtered.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    case BrowserAudioSort.largest:
      filtered.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    case BrowserAudioSort.recent:
      filtered.sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
  }
  return filtered;
}

/// Reordena la cola activa (índices ajustados por `onReorderItem`) conservando la pista actual.
BrowserAudioPlayerState reorderAudioQueue(
  BrowserAudioPlayerState s,
  int oldIndex,
  int newIndex,
) {
  if (oldIndex < 0 || oldIndex >= s.queue.length) return s;
  final target = newIndex.clamp(0, s.queue.length - 1);
  if (target == oldIndex) return s;
  final currentId = s.current?.id;
  final list = [...s.queue];
  final moved = list.removeAt(oldIndex);
  list.insert(target, moved);
  final nextCur = currentId == null
      ? s.currentIndex
      : list.indexWhere((t) => t.id == currentId);
  return s.copyWith(
    queue: List.unmodifiable(list),
    currentIndex: nextCur >= 0 ? nextCur : s.currentIndex,
  );
}
