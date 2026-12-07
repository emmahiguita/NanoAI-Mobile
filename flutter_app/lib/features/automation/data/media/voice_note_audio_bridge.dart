// voice_note_audio_bridge.dart — Puente nativo de reproducción real para notas de voz (capa Data).
//
// QUÉ HACE:
// Comunica la capa de presentación (`VoiceNotePlayerCard`) con `NanoVoiceNotePlayer` (`com.nanoai/speech`)
// para ejecutar play/reanudación, pausa conservando posición, seek en milisegundos, velocidad real
// (`PlaybackParams`) y lectura de posición real del hardware (`MediaPlayer.currentPosition`).
//
// CÓMO FUNCIONA:
// Mantiene `activePathNotifier` como única fuente de verdad (Single Source of Truth) para que al
// reproducir una segunda nota de voz la primera actualice inmediatamente su estado a pausado.
//
// POR QUÉ EXISTE:
// Aísla el `MethodChannel` en la capa `data/media` (Clean Architecture + DIP/SRP, < 199 líneas).
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/platform/desktop_speech_bridge.dart';
import '../../../../core/services/runtime_channels.dart';

/// Estado instantáneo devuelto por el reproductor nativo Android/iOS.
final class VoiceNotePlaybackStatus {
  const VoiceNotePlaybackStatus({
    required this.playing,
    required this.positionMs,
    required this.durationMs,
    this.path,
  });

  final bool playing;
  final int positionMs;
  final int durationMs;
  final String? path;
}

/// Coordinador compartido de reproducción de notas de voz sobre `com.nanoai/speech`.
final class VoiceNoteAudioBridge {
  VoiceNoteAudioBridge._();

  static final VoiceNoteAudioBridge instance = VoiceNoteAudioBridge._();
  static const MethodChannel _channel = MethodChannel(NanoRuntimeChannels.speech);

  /// Ruta actualmente dueña del reproductor nativo para exclusión mutua entre tarjetas.
  final ValueNotifier<String?> activePathNotifier = ValueNotifier<String?>(null);

  bool get _isWin => !kIsWeb && Platform.isWindows;

  /// Inicia o reanuda [path] con velocidad real [speed] y posición opcional [positionMs].
  Future<bool> play(
    String path, {
    double speed = 1.0,
    int positionMs = -1,
  }) async {
    final args = {'path': path, 'speed': speed, 'positionMs': positionMs};
    try {
      activePathNotifier.value = path;
      final ok = _isWin
          ? await DesktopSpeechBridge.invokeBool('playAudioFile', args)
          : (await _channel.invokeMethod<bool>('playAudioFile', args) ?? false);
      if (!ok && activePathNotifier.value == path) {
        activePathNotifier.value = null;
      }
      return ok;
    } catch (_) {
      if (activePathNotifier.value == path) activePathNotifier.value = null;
      return false;
    }
  }

  /// Pausa conservando la posición actual de reproducción.
  Future<void> pause() async {
    try {
      if (_isWin) {
        await DesktopSpeechBridge.invokeBool('pauseAudioFile');
      } else {
        await _channel.invokeMethod<bool>('pauseAudioFile');
      }
    } catch (_) {}
  }

  /// Detiene y libera el reproductor únicamente si pertenece a [ownerPath].
  Future<void> stopIfOwner(String ownerPath) async {
    if (activePathNotifier.value != ownerPath) return;
    activePathNotifier.value = null;
    try {
      if (_isWin) {
        await DesktopSpeechBridge.invokeBool('stopAudioFile');
      } else {
        await _channel.invokeMethod<bool>('stopAudioFile');
      }
    } catch (_) {}
  }

  /// Salta a [positionMs] milisegundos en la nota de voz activa.
  Future<void> seek(int positionMs) async {
    try {
      if (_isWin) {
        await DesktopSpeechBridge.invokeBool('seekAudioFile', {
          'positionMs': positionMs,
        });
      } else {
        await _channel.invokeMethod<bool>('seekAudioFile', {
          'positionMs': positionMs,
        });
      }
    } catch (_) {}
  }

  /// Aplica velocidad real (`1.0x`, `1.5x`, `2.0x`) sobre el motor nativo de audio.
  Future<void> setSpeed(double speed) async {
    try {
      if (_isWin) {
        await DesktopSpeechBridge.invokeBool('setAudioSpeed', {'speed': speed});
      } else {
        await _channel.invokeMethod<bool>('setAudioSpeed', {'speed': speed});
      }
    } catch (_) {}
  }

  /// Consulta la posición y estado reales del hardware multimedia.
  Future<VoiceNotePlaybackStatus> getStatus() async {
    try {
      final raw = _isWin
          ? await DesktopSpeechBridge.invokeMap('getAudioStatus')
          : await _channel.invokeMapMethod<String, dynamic>('getAudioStatus');
      if (raw == null) {
        return const VoiceNotePlaybackStatus(playing: false, positionMs: 0, durationMs: 0);
      }
      return VoiceNotePlaybackStatus(
        playing: raw['playing'] == true,
        positionMs: (raw['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
        path: raw['path']?.toString(),
      );
    } catch (_) {
      return const VoiceNotePlaybackStatus(playing: false, positionMs: 0, durationMs: 0);
    }
  }
}
