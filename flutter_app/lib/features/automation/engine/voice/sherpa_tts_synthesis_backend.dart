// sherpa_tts_synthesis_backend.dart — Voz neural offline (Supertonic→Piper→VITS) por
// oraciones en isolate; reproduce por LiveAudioChannel/WAV+MCI con fallback (< 199).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/services/voice/desktop_pcm_tts_player.dart';
import '../../../../core/services/voice/live_audio_channel.dart';
import '../../../../core/services/voice/nano_tts_voice_resolver.dart';
import '../../../../core/services/voice/sherpa_tts_model_spec.dart';
import '../../../../core/services/voice/spoken_text_cleaner.dart';
import 'sherpa_tts_worker.dart';
import 'voice_runtime.dart';

class SherpaTtsSynthesisBackend
    implements SpeechSynthesisBackend, CompletedSpeechSynthesisBackend {
  SherpaTtsSynthesisBackend({
    required SpeechSynthesisBackend fallback,
    LiveAudioChannel? audio,
    this.rmsOut,
    bool Function()? enabled,
  }) : _fallback = fallback,
       _audio = audio ?? LiveAudioChannel(),
       _enabled = enabled ?? _alwaysEnabled {
    // Pre-carga la voz al arrancar la conversación: evita el silencio de carga
    // del modelo (5-20s en Supertonic) en la primera respuesta.
    unawaited(_warmUp());
  }

  Future<void> _warmUp() async {
    if (_desktopPlayback) return;
    final spec = await NanoTtsVoiceResolver.resolveBest();
    if (spec == null) return;
    await _ensureWorkerFor(spec);
  }

  final SpeechSynthesisBackend _fallback;
  final LiveAudioChannel _audio;
  final ValueNotifier<double>? rmsOut;
  final bool Function() _enabled;

  SherpaTtsWorker? _worker;
  Future<SherpaTtsWorker?>? _spawning;
  Timer? _idleUnloadTimer;
  bool _speaking = false;
  bool _cancelled = false;

  static bool _alwaysEnabled() => true;

  bool get _desktopPlayback => DesktopPcmTtsPlayer.supported;

  @override
  Future<bool> speak(String text) => speakAndWait(text, onlineVoice: false);

  @override
  Future<bool> speakAndWait(String text, {bool onlineVoice = false}) async {
    if (!_enabled() || LiveAudioChannel.audioOutputMuted.value) return false;
    final clean = SpokenTextCleaner.clean(text);
    if (clean.isEmpty) return false;
    if (onlineVoice &&
        !_desktopPlayback &&
        !await NanoTtsVoiceResolver.hasAnyLocalVoice()) {
      return _speakFallback(clean, onlineVoice: true);
    }
    final spec = await NanoTtsVoiceResolver.resolveBest();
    if (spec == null) {
      unawaited(NanoTtsVoiceResolver.triggerBestDownload());
      return _speakFallback(clean, onlineVoice: onlineVoice);
    }
    unawaited(NanoTtsVoiceResolver.triggerUpgradeIfAvailable(spec));
    final worker = await _ensureWorkerFor(spec);
    if (worker == null) {
      return _speakFallback(clean, onlineVoice: onlineVoice);
    }

    _cancelled = false;
    _speaking = true;
    var openedAudio = false;
    var totalBytes = 0;
    var desktopPlayed = false;
    final sw = Stopwatch();
    try {
      final sentences = _splitSentences(clean);
      Future<Uint8List>? pending = worker.synthesize(sentences.first);
      for (var i = 0; i < sentences.length; i++) {
        if (_cancelled) return false;
        final pcm = await pending!;
        pending = i + 1 < sentences.length ? worker.synthesize(sentences[i + 1]) : null;
        if (_cancelled) return false;
        if (pcm.isEmpty) continue;

        if (_desktopPlayback) {
          final played = await DesktopPcmTtsPlayer.instance.play(
            pcm, sampleRate: 24000, isCancelled: () => _cancelled);
          if (played) {
            desktopPlayed = true;
            continue;
          }
          return _cancelled ? false : _speakFallback(clean, onlineVoice: onlineVoice);
        }

        if (!openedAudio) {
          openedAudio = await _audio.startDuplex(captureMic: false);
          if (!openedAudio) {
            return _speakFallback(clean, onlineVoice: onlineVoice);
          }
          sw.start();
        }
        totalBytes += pcm.length;
        const chunkSize = 4800; // 100ms @ 24kHz 16-bit mono
        for (var offset = 0; offset < pcm.length && !_cancelled; offset += chunkSize) {
          final end = (offset + chunkSize).clamp(0, pcm.length);
          final slice = Uint8List.sublistView(pcm, offset, end);
          rmsOut?.value = LiveAudioChannel.normalizedPcmRms(slice);
          await _audio.writePcm(slice);
        }
        if (i + 1 < sentences.length) await _audio.writePcm(Uint8List(6240)); // pausa ~130ms
      }

      if (totalBytes == 0 && !_cancelled && !desktopPlayed) {
        return _speakFallback(clean, onlineVoice: onlineVoice);
      }
      if (!_cancelled && !desktopPlayed) {
        final totalMs = (totalBytes * 1000) ~/ 48000;
        final waitMs = (totalMs - sw.elapsedMilliseconds + 180).clamp(150, 35000);
        final deadline = DateTime.now().add(Duration(milliseconds: waitMs));
        while (!_cancelled && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        }
        return !_cancelled;
      }
      return false;
    } catch (e) {
      debugPrint('[sherpa_tts] synthesis fallback: $e');
    } finally {
      _speaking = false;
      rmsOut?.value = 0.0;
      if (openedAudio) await _audio.stopDuplex();
      if (spec.kind == SherpaTtsModelKind.supertonic) _scheduleIdleUnload();
    }
    if (_cancelled) return false;
    return _speakFallback(clean, onlineVoice: onlineVoice);
  }

  Future<SherpaTtsWorker?> _ensureWorkerFor(SherpaTtsModelSpec spec) async {
    final current = _worker;
    if (current != null && current.spec.key == spec.key) return current;
    final pending = _spawning;
    if (pending != null) {
      final spawned = await pending;
      if (spawned != null && spawned.spec.key == spec.key) {
        _worker = spawned;
        return spawned;
      }
      spawned?.dispose();
    }
    // La voz cambió (o aún no hay worker): liberar el anterior y respawnear.
    current?.dispose();
    _worker = null;
    final future = SherpaTtsWorker.spawn(spec: spec);
    _spawning = future;
    try {
      _worker = await future;
      return _worker;
    } finally {
      if (identical(_spawning, future)) _spawning = null;
    }
  }

  /// NanoRuntime: Supertonic hiberna tras 300s de inactividad (60s originales
  /// forzaban recarga frecuente = pausas largas al retomar la voz).
  void _scheduleIdleUnload() {
    _idleUnloadTimer?.cancel();
    _idleUnloadTimer = Timer(const Duration(seconds: 300), () {
      if (_speaking) return;
      _worker?.dispose();
      _worker = null;
    });
  }
  static List<String> _splitSentences(String text) {
    final parts = text
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? [text] : parts;
  }

  Future<bool> _speakFallback(String text, {required bool onlineVoice}) async {
    final fb = _fallback;
    if (fb is CompletedSpeechSynthesisBackend) {
      return fb.speakAndWait(text, onlineVoice: onlineVoice);
    }
    return fb.speak(text);
  }

  @override
  Future<void> stop() async {
    _cancelled = true;
    _speaking = false;
    rmsOut?.value = 0.0;
    await _audio.flushOutput();
    await _audio.stopDuplex();
    unawaited(DesktopPcmTtsPlayer.instance.stop());
    await _fallback.stop();
  }

  @override
  Future<bool> isSpeaking() async => _speaking || await _fallback.isSpeaking();

  /// Termina el isolate worker y libera `OfflineTts` de forma determinista.
  void dispose() {
    _cancelled = true;
    _idleUnloadTimer?.cancel();
    _worker?.dispose();
    _worker = null;
  }
}
