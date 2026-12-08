import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../runtime_channels.dart';

/// Frame de audio PCM 16kHz mono 16-bit capturado por el micrófono nativo.
class LiveMicFrame {
  const LiveMicFrame({required this.pcm, required this.rms});

  final Uint8List pcm;
  final double rms;
}

/// Puente Dart hacia los canales nativos `com.nanoai/live_audio` y `live_audio_mic`.
///
/// QUÉ HACE: abre captura y reproducción PCM simultáneas con AEC hardware.
/// CÓMO FUNCIONA: invoca MethodChannel para control y EventChannel para frames.
/// POR QUÉ: permite streaming full-duplex y flushOutput() en <20ms al interrumpir.
class LiveAudioChannel {
  LiveAudioChannel({
    Future<bool> Function()? requestPermissions,
  }) : _requestPermissions = requestPermissions;

  /// Compuerta global reactiva para activar/silenciar salida de audio en toda la app.
  static final ValueNotifier<bool> audioOutputMuted = ValueNotifier<bool>(false);

  /// Alterna o fija el estado de silencio global deteniendo cualquier audio en curso.
  static Future<void> setMuted(bool muted, {Future<void> Function()? stopTts}) async {
    audioOutputMuted.value = muted;
    if (muted) {
      await stopTts?.call();
      try {
        await _method.invokeMethod<void>('flushOutput');
      } catch (_) {}
    }
  }

  static const _method = MethodChannel(NanoRuntimeChannels.liveAudio);
  static const _micStream = EventChannel(NanoRuntimeChannels.liveAudioMic);

  final Future<bool> Function()? _requestPermissions;

  /// Stream continuo de frames PCM (~20ms) con su RMS normalizado (0..1).
  ///
  /// Android e iOS comparten el mismo EventChannel: el handler nativo de iOS
  /// (`NanoLiveAudioHandler`) ya emite `pcm`/`rms` desde `AVAudioEngine`. Antes
  /// se excluía iOS aquí y la conversación de voz quedaba sin micrófono.
  Stream<LiveMicFrame> get micFrames {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return const Stream.empty();
    }
    return _micStream
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) {
          final map = event as Map;
          final rawPcm = map['pcm'];
          final pcm = rawPcm is Uint8List
              ? rawPcm
              : Uint8List.fromList(List<int>.from(rawPcm as List));
          final rms = (map['rms'] as num?)?.toDouble() ?? 0.0;
          return LiveMicFrame(pcm: pcm, rms: rms.clamp(0.0, 1.0));
        });
  }

  Future<bool> startDuplex({bool captureMic = true}) async {
    try {
      return await _method.invokeMethod<bool>('startDuplex', {
            'captureMic': captureMic,
          }) ==
          true;
    } on PlatformException catch (e) {
      if (e.code == 'mic_permission_denied' && _requestPermissions != null) {
        final granted = await _requestPermissions();
        if (granted) {
          return await _method.invokeMethod<bool>('startDuplex', {
                'captureMic': captureMic,
              }) ==
              true;
        }
      }
      debugPrint('[live_audio] startDuplex error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> writePcm(Uint8List pcm) async {
    if (audioOutputMuted.value || pcm.isEmpty) return false;
    try {
      return await _method.invokeMethod<bool>('writePcm', {'pcm': pcm}) == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> flushOutput() async {
    try {
      await _method.invokeMethod<void>('flushOutput');
    } catch (_) {}
  }

  Future<void> stopDuplex() async {
    try {
      await _method.invokeMethod<void>('stopDuplex');
    } catch (_) {}
  }

  /// Calcula el RMS normalizado (0..1) de un chunk PCM16 little-endian.
  static double normalizedPcmRms(Uint8List pcm) {
    final samples = pcm.length ~/ 2;
    if (samples <= 0) return 0.0;
    var sum = 0.0;
    for (var i = 0; i + 1 < pcm.length; i += 2) {
      var sample = (pcm[i + 1] << 8) | (pcm[i] & 0xFF);
      if (sample >= 0x8000) sample -= 0x10000;
      final norm = sample / 32768.0;
      sum += norm * norm;
    }
    return (math.sqrt(sum / samples) * 3.2).clamp(0.0, 1.0);
  }
}
