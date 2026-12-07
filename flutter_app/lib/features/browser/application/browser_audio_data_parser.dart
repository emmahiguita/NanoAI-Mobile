// browser_audio_data_parser.dart — Transformador de telemetría JS a MediaSession nativa.
//
// QUÉ HACE:
// Convierte payloads crudos del puente JS `audioState` en `MediaItem`, `MediaControl` y
// `PlaybackState` exponiendo todas las `MediaAction` requeridas por Android, Lockscreen y Bluetooth.
//
// CÓMO FUNCIONA:
// Sanea duraciones/velocidades/artworks, compara igualdad real de controles (`listEquals`) y
// devuelve `null` en [nextPlaybackState] si el evento es redundante para ahorrar IPC Binder.
//
// POR QUÉ EXISTE:
// Separa el mapeo puro de datos del ciclo de vida de `BrowserAudioHandler` por SRP (< 199 líneas).
library;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

/// Convierte datos sin procesar del puente JS a contratos nativos de `audio_service`.
abstract final class BrowserAudioDataParser {
  static double positiveNumber(Object? value, double fallback) =>
      value is num && value.isFinite && value >= 0 ? value.toDouble() : fallback;

  static Duration duration(Object? value) => Duration(
        milliseconds:
            (positiveNumber(value, 0).clamp(0, 31536000) * 1000).round(),
      );

  static Uri? artwork(Object? value) {
    final uri = Uri.tryParse(value?.toString() ?? '');
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri
        : null;
  }

  static MediaItem toMediaItem(String sourceId, Map data, Duration dur) {
    final title = data['title']?.toString().trim() ?? '';
    return MediaItem(
      id: '$sourceId:${data['mediaId'] ?? ''}',
      title: title.isEmpty ? 'Audio del navegador' : title,
      artist: data['artist']?.toString(),
      duration: dur > Duration.zero ? dur : null,
      artUri: artwork(data['artwork']),
    );
  }

  /// Construye la lista ordenada de botones nativos de notificación preservando Prev/Next.
  static List<MediaControl> buildControls({
    required bool playing,
    required List<MediaControl> currentControls,
    bool? prev,
    bool? next,
  }) => [
    if (prev ?? currentControls.contains(MediaControl.skipToPrevious))
      MediaControl.skipToPrevious,
    playing ? MediaControl.pause : MediaControl.play,
    if (next ?? currentControls.contains(MediaControl.skipToNext))
      MediaControl.skipToNext,
    MediaControl.stop,
  ];

  /// Calcula las acciones del sistema Android/Bluetooth AVRCP activas según la pista actual.
  static Set<MediaAction> buildSystemActions({
    required List<MediaControl> controls,
    required Duration duration,
  }) => {
    MediaAction.play,
    MediaAction.pause,
    MediaAction.playPause,
    MediaAction.stop,
    if (controls.contains(MediaControl.skipToPrevious))
      MediaAction.skipToPrevious,
    if (controls.contains(MediaControl.skipToNext)) MediaAction.skipToNext,
    if (duration > Duration.zero) MediaAction.seek,
  };

  /// Calcula el siguiente [PlaybackState] o `null` si el evento `timeupdate` es redundante.
  static PlaybackState? nextPlaybackState({
    required PlaybackState current,
    required Map data,
    required Duration duration,
  }) {
    final playing = data['playing'] == true;
    final buffering = data['buffering'] == true;
    final controls = buildControls(
      playing: playing,
      currentControls: current.controls,
      prev: data['previous'] == true,
      next: data['next'] == true,
    );
    final proc =
        buffering ? AudioProcessingState.buffering : AudioProcessingState.ready;
    final pos = BrowserAudioDataParser.duration(data['position']);
    final spd = positiveNumber(data['speed'], 1);
    final redundant = current.playing == playing &&
        current.processingState == proc &&
        current.speed == spd &&
        listEquals(current.controls, controls) &&
        (current.position - pos).abs() < const Duration(milliseconds: 1500);
    if (redundant) return null;
    return current.copyWith(
      controls: controls,
      androidCompactActionIndices: List.generate(
        controls.length.clamp(1, 3),
        (i) => i,
      ),
      systemActions: buildSystemActions(controls: controls, duration: duration),
      playing: playing,
      processingState: proc,
      updatePosition: pos,
      speed: spd,
    );
  }

  /// Estado optimista al pulsar Play/Pause desde notificación, mini-reproductor o auriculares.
  static PlaybackState toggledState(PlaybackState current, bool playing) {
    final controls = buildControls(
      playing: playing,
      currentControls: current.controls,
    );
    return current.copyWith(
      playing: playing,
      controls: controls,
      androidCompactActionIndices: List.generate(
        controls.length.clamp(1, 3),
        (i) => i,
      ),
    );
  }

  /// Mantiene estado `buffering` entre pistas para que Android conserve el ForegroundService.
  static PlaybackState trackTransitionState(PlaybackState current) =>
      current.copyWith(
        playing: false,
        processingState: AudioProcessingState.buffering,
      );
}
