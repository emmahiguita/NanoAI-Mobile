import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'live_audio_channel.dart';
import 'nano_neural_audio_frontend.dart';
import 'nano_sherpa_kws_model_store.dart';
import 'nano_sherpa_wake_word_engine.dart';
import 'voice_keyword_router.dart';

/// Compuerta de micrófono, limpieza neuronal (GTCRN + Silero VAD) y Wake Word.
///
/// QUÉ HACE:
/// Procesa cada chunk PCM 16kHz a través de [NanoNeuralAudioFrontend] (limpieza de ruido
/// y detección neuronal de voz), aplica standby por Wake Word ([NanoSherpaWakeWordEngine])
/// y enruta keywords rápidas ([VoiceKeywordRouter]).
///
/// CÓMO FUNCIONA:
/// - Inicializa GTCRN + Silero VAD en background sin bloquear la conexión Live.
/// - Cuando Nano está hablando (`assistantSpeaking == true`) y Silero VAD está listo,
///   solo transmite si detecta voz humana real (reduce falsos *barge-in* por golpes/ruido).
/// - Libera determinísticamente todos los motores nativos en `dispose()`.
///
/// POR QUÉ EXISTE:
/// Eleva la precisión de escucha en ruido real manteniendo `LiveVoiceSession` < 199 líneas (SRP).
class LiveVoiceMicGate {
  final NanoSherpaWakeWordEngine _wakeEngine = NanoSherpaWakeWordEngine();
  final NanoNeuralAudioFrontend _frontend = NanoNeuralAudioFrontend();
  final VoiceKeywordRouter _keywords = VoiceKeywordRouter();
  final ValueNotifier<bool> standby = ValueNotifier<bool>(false);

  /// Permite alternar GTCRN en caliente para pruebas A/B en dispositivo.
  bool get denoiserEnabled => _frontend.enableDenoiser;
  set denoiserEnabled(bool value) => _frontend.enableDenoiser = value;

  /// Inicia o descarga en segundo plano los modelos neuronales MIT (`silero_vad` + `gtcrn`).
  void warmUpFrontend() => unawaited(_frontend.initialize());

  /// Activa o desactiva el modo standby por Wake Word offline (Sherpa-ONNX).
  Future<bool> setStandby(bool enabled) async {
    _keywords.requireWakeWord = enabled;
    if (enabled) {
      // V06: el modelo KWS no viene embebido; descargarlo bajo demanda antes de init.
      await NanoSherpaKwsModelStore.instance.ensureDownloaded();
      await _wakeEngine.initialize();
    }
    standby.value = enabled && _wakeEngine.isReady;
    return standby.value;
  }

  /// Devuelve el PCM16 limpio listo para enviar a Gemini Live, o `null` si debe suprimirse.
  Uint8List? processForTransmit(
    LiveMicFrame frame, {
    required bool assistantSpeaking,
  }) {
    final processed = _frontend.processPcm16(frame.pcm);
    if (standby.value && _wakeEngine.isReady) {
      if (_wakeEngine.processPcm16(processed.pcm16k) == null) return null;
      standby.value = false;
      HapticFeedback.mediumImpact();
      return processed.pcm16k;
    }
    // Mientras Nano habla, exige voz humana real (Silero VAD) para evitar falsos barge-in.
    // V17: si el VAD aún no está listo, suprime todo para que el altavoz no auto-dispara.
    if (assistantSpeaking && (!_frontend.hasVad || !processed.hasSpeech)) {
      return null;
    }
    return processed.pcm16k;
  }

  static final RegExp _backchannelPattern = RegExp(
    r'^(?:aj[aá]|mjm|mm+|hmm+|uh[\s-]?huh|oh|ah|eh|ya|ok(?:ay)?|vale|claro|s[ií]\s+aj[aá]|mmm)[.!?\s]*$',
    caseSensitive: false,
  );

  /// Indica si [text] es una muletilla breve de escucha que no debe interrumpir al agente.
  static bool isBackchannel(String text) {
    final clean = text.trim();
    return clean.isNotEmpty && clean.length <= 16 && _backchannelPattern.hasMatch(clean);
  }

  /// Evalúa una transcripción de usuario contra el router rápido de keywords.
  /// Ignora *backchannels* cuando el asistente está hablando (patrón Adaptive Interruption).
  Future<bool> handleUserTranscript(String text, {bool assistantSpeaking = false}) {
    if (assistantSpeaking && isBackchannel(text)) return Future.value(false);
    return _keywords.tryHandle(text);
  }

  void reset() => _keywords.reset();

  void dispose() {
    _frontend.dispose();
    _wakeEngine.dispose();
    standby.dispose();
  }
}
