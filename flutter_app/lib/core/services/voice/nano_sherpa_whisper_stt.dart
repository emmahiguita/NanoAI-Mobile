// nano_sherpa_whisper_stt.dart — Motor STT offline delegado a un worker isolate persistente.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../performance/nano_device_performance_tier.dart';
import '../nano_runtime_api.dart';
import 'nano_pcm_wav_encoder.dart';
import 'nano_sherpa_whisper_worker.dart';
import 'nano_whisper_model_store.dart';

/// Motor STT 100% offline en español adaptable a cualquier nivel de RAM.
///
/// QUÉ HACE: Transcribe bloques PCM 16kHz y archivos de audio delegando la
///           decodificación C++ a un único [NanoSherpaWhisperWorker] (sin races).
///
/// CÓMO FUNCIONA: segmenta por silencio (≤24s) y convierte PCM→Float32 en el
///                isolate principal (CPU-ligero); solo la decodificación vive en
///                el worker, un segmento a la vez, sin timeouts que abandonen trabajo.
///
/// POR QUÉ EXISTE: mantiene estabilidad total en gamas de 2 GB a 16+ GB (< 199 líneas).
class NanoSherpaWhisperStt {
  NanoSherpaWhisperStt._();
  static final NanoSherpaWhisperStt instance = NanoSherpaWhisperStt._();

  static const int _sampleRate = 16000;
  static final RegExp _hallucinationPattern = RegExp(
    r'^(?:\[.*\]|\(.*\)|subt[ií]tulos.*|amara\.org.*|gracias por ver.*|\.+)$',
    caseSensitive: false,
  );

  NanoSherpaWhisperWorker? _worker;
  String? _loadedEncoderPath;
  Future<NanoSherpaWhisperWorker?>? _loading;
  Timer? _idleUnloadTimer;
  bool _decoding = false;
  bool _disposed = false;

  /// Transcribe un bloque `PCM16 16kHz mono` delegando cada segmento al worker.
  Future<String?> transcribePcm16(Uint8List pcm16k, {String language = 'es'}) async {
    if (_disposed || _decoding || pcm16k.length < 1600) return null;
    _idleUnloadTimer?.cancel();
    final worker = await _ensureRecognizer(language: language);
    if (worker == null || _disposed) return null;

    final segments = NanoPcmWavEncoder.splitPcm16AtSilence(pcm16k, maxSeconds: 24);
    _decoding = true;
    final recognizedParts = <String>[];
    try {
      for (final seg in segments) {
        if (_disposed) break;
        final raw = await worker.transcribe(
          _pcm16ToFloat32(seg),
          sampleRate: _sampleRate,
        );
        if (raw == null) {
          // Worker muerto a mitad: liberar y devolver lo reconocido hasta ahora.
          _releaseNative();
          break;
        }
        final clean = raw.trim();
        if (clean.isNotEmpty && !_hallucinationPattern.hasMatch(clean)) {
          recognizedParts.add(clean);
        }
      }
      final joined = recognizedParts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      return joined.isEmpty ? null : joined;
    } catch (e) {
      debugPrint('[whisper_stt] decode error: $e');
      return null;
    } finally {
      _decoding = false;
      if (_disposed) {
        _releaseNative();
      } else {
        _scheduleIdleUnload();
      }
    }
  }

  /// Decodifica y transcribe un archivo multimedia (`.opus`, `.m4a`, `.mp3`, `.wav`).
  Future<String?> transcribeAudioFile(File audioFile, {String language = 'es'}) async {
    if (!await audioFile.exists() || await audioFile.length() == 0) return null;
    File? tempWav;
    try {
      var target = audioFile;
      if (!audioFile.path.toLowerCase().endsWith('.wav')) {
        final wavPath = await NanoRuntimeApi.instance.convertAudioToWav(audioFile.path);
        if (wavPath == null) return null;
        target = File(wavPath);
        tempWav = target;
      }
      final wavBytes = await target.readAsBytes();
      final pcm16k = NanoPcmWavEncoder.decodeWavToPcm16kMono(wavBytes);
      if (pcm16k == null || pcm16k.isEmpty) return null;
      return await transcribePcm16(pcm16k, language: language);
    } catch (e) {
      debugPrint('[whisper_stt] file error: $e');
      return null;
    } finally {
      if (tempWav != null) {
        try {
          if (await tempWav.exists()) await tempWav.delete();
        } catch (_) {}
      }
    }
  }

  /// Programa la liberación idle del worker (45s en RAM baja, 180s en media/alta).
  void _scheduleIdleUnload() {
    _idleUnloadTimer?.cancel();
    final lowRam = NanoDevicePerformanceTier.instance.isLowRam;
    final ttl = Duration(seconds: lowRam ? 45 : 180);
    _idleUnloadTimer = Timer(ttl, () {
      if (!_decoding) _releaseNative();
    });
  }

  /// Garantiza un worker vivo con el modelo adecuado: reutiliza, re-spawnea si
  /// cambió el encoder o si el worker murió, o devuelve null si aún no hay modelo.
  Future<NanoSherpaWhisperWorker?> _ensureRecognizer({required String language}) async {
    final store = NanoWhisperModelStore.instance;
    if (!await store.checkReady()) {
      unawaited(store.ensureDownloaded());
      return null;
    }
    final enc = store.encoderPath;
    final dec = store.decoderPath;
    final tok = store.tokensPath;
    if (enc == null || dec == null || tok == null) return null;

    final current = _worker;
    if (current != null && current.isAlive && _loadedEncoderPath == enc) {
      return current;
    }
    final pending = _loading;
    if (pending != null) return pending;

    _releaseNative(); // Descarta worker previo (modelo cambiado o ya muerto).
    final langCode = language.split(RegExp(r'[-_]')).first.toLowerCase();
    final future = NanoSherpaWhisperWorker.spawn(
      encoder: enc,
      decoder: dec,
      tokens: tok,
      langCode: langCode.isEmpty ? 'es' : langCode,
      threads: _threadsForTier(),
    );
    _loading = future;
    try {
      final spawned = await future;
      if (spawned != null) {
        _worker = spawned;
        _loadedEncoderPath = enc;
      }
      return _worker;
    } finally {
      if (identical(_loading, future)) _loading = null;
    }
  }

  /// Hilos CPU según la RAM real: 2 en gama baja, 3 en media, 4 en alta.
  int _threadsForTier() {
    final tier = NanoDevicePerformanceTier.instance;
    return tier.isLowRam ? 2 : (tier.isHighRam ? 4 : 3);
  }

  /// Mata el worker y cancela temporizadores; idempotente.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _idleUnloadTimer?.cancel();
    if (!_decoding) _releaseNative();
  }

  /// Libera el worker actual (dispose) y resetea el estado del modelo.
  void _releaseNative() {
    _idleUnloadTimer?.cancel();
    final worker = _worker;
    _worker = null;
    _loadedEncoderPath = null;
    worker?.dispose();
  }

  /// Convierte `PCM16 LE` a `Float32` normalizado en [-1, 1].
  static Float32List _pcm16ToFloat32(Uint8List pcm) {
    final n = pcm.length ~/ 2;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      var s = (pcm[i * 2 + 1] << 8) | (pcm[i * 2] & 0xFF);
      if (s >= 0x8000) s -= 0x10000;
      out[i] = s / 32768.0;
    }
    return out;
  }
}
