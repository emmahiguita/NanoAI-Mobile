import 'dart:async';
import 'package:flutter/widgets.dart';
import '../../../core/services/nano_runtime_api.dart';
import '../../../core/services/voice/nano_hybrid_stt_service.dart';
import '../../automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import '../../automation/engine/voice/orchestration/voice_transcript_rescorer.dart';
import '../../automation/engine/voice/voice_runtime.dart';
import 'nano_ai_controller.dart';
import 'nano_assistant_conversation.dart';
import 'nano_ai_models.dart';

/// Dictado y lectura del búho sobre la sesión compartida de Nano en producción.
///
/// QUÉ HACE:
/// Prepara el borrador dictado por voz (desde una frase corta hasta un párrafo completo)
/// sin ejecutar acciones automáticamente hasta que el usuario revise y confirme.
///
/// CÓMO FUNCIONA:
/// Segunda pulsación en `toggle()` invoca `finishVoiceRecognition()` para procesar lo dicho
/// sin descartarlo, mientras que `stop()` cancela al cambiar el ciclo de vida de la app.
class NanoAssistantVoice with WidgetsBindingObserver {
  NanoAssistantVoice(
    this.current, {
    NanoRuntimeApi? api,
    VoiceSessionManager? session,
  }) : _api = api ?? NanoRuntimeApi.instance,
       _session = session {
    WidgetsBinding.instance.addObserver(this);
  }
  final NanoAiController Function() current;
  final NanoRuntimeApi _api;
  final VoiceSessionManager? _session;
  final Object _voiceOwner = Object();
  late final conversation = NanoAssistantConversation(current, _session);
  bool _startingConversation = false;
  bool _capturing = false, _speaking = false, _disposed = false;
  int _generation = 0;

  /// Inicia dictado o cierra la grabación actual transcribiendo todo lo hablado.
  Future<void> toggle() async {
    if (_disposed || _startingConversation || conversation.isActive) return;
    if (_capturing) {
      current().reportStatus('Transcribiendo tu dictado…');
      await _api.finishVoiceRecognition();
      return;
    }
    final owner = current();
    if (owner.isBusy || owner.activity == NanoActivity.acting) return;
    await stopReading();
    _capturing = true;
    final token = ++_generation;
    owner.setListening(true);
    owner.reportStatus('Escuchando… Pulsa el micrófono para finalizar.');
    final partialSub = _api.voicePartialStream.listen((partial) {
      final clean = partial.trim();
      if (!_disposed && token == _generation && clean.isNotEmpty) {
        owner.reportStatus('"$clean"');
      }
    });
    try {
      final contacts = VoiceActionOrchestrator.shared.cachedContactNames;
      final hints = VoiceTranscriptRescorer.buildBiasingHints(contactNames: contacts);
      final text = await NanoHybridSttService.instance
          .captureAndTranscribe(
            manualDictation: true,
            biasingHints: hints,
            knownContacts: contacts,
            onStatus: (status) {
              if (!_disposed && token == _generation) owner.reportStatus(status);
            },
          )
          .timeout(const Duration(seconds: 75));
      if (_disposed || token != _generation || !identical(owner, current())) {
        return;
      }
      if (text == null || text.trim().isEmpty) {
        owner.reportStatus('No se reconoció texto claro. Puedes volver a dictar.');
      } else {
        owner.queueDictation(text.trim());
        owner.reportStatus('Dictado preparado. Revisa la instrucción antes de ejecutar.');
      }
    } on TimeoutException {
      await _releaseCapture();
      if (!_disposed && token == _generation) {
        owner.reportStatus('Dictado finalizado por límite de tiempo.');
      }
    } on Object {
      if (!_disposed && token == _generation) {
        owner.reportStatus('No se pudo usar el micrófono. Revisa su permiso.');
      }
    } finally {
      await partialSub.cancel();
      if (token == _generation) {
        _capturing = false;
        if (!_disposed &&
            identical(owner, current()) &&
            owner.activity == NanoActivity.listening) {
          owner.setListening(false);
        }
      }
    }
  }

  Future<void> _releaseCapture() async {
    final session = _session;
    await _api.cancelVoiceRecognition();
    if (session != null && session.isOwnedBy(_voiceOwner)) {
      await session.stop(owner: _voiceOwner);
    }
  }

  Future<void> startConversation() async {
    if (_disposed || _capturing || _startingConversation || conversation.isActive) {
      return;
    }
    _startingConversation = true;
    final token = _generation;
    try {
      await stopReading();
      if (!_disposed && token == _generation) await conversation.start();
    } finally {
      _startingConversation = false;
    }
  }

  Future<void> read(String text) async {
    if (_speaking &&
        (_session?.isOwnedBy(_voiceOwner) ?? await _api.isSpeechActive())) {
      await stopReading();
    } else {
      await startReading(text);
    }
  }

  Future<bool> startReading(String text) async {
    if (_disposed || text.trim().isEmpty || _capturing || conversation.isActive) {
      return false;
    }
    final session = _session;
    if (session == null) {
      _speaking = await _api.speak(text);
    } else {
      await session.respond(text, owner: _voiceOwner);
      _speaking = session.isOwnedBy(_voiceOwner) && session.state != VoiceSessionState.idle;
    }
    if (!_speaking && !_disposed) {
      current().reportStatus('La lectura de voz no está disponible.');
    }
    return _speaking;
  }

  Future<void> stopReading() async {
    if (!_speaking) return;
    _speaking = false;
    final session = _session;
    if (session == null) {
      await _api.stopVoicePlayback();
      return;
    }
    if (session.isOwnedBy(_voiceOwner)) await session.stop(owner: _voiceOwner);
  }

  Future<void> stop() async {
    ++_generation;
    await conversation.stop();
    if (_capturing) {
      _capturing = false;
      await _releaseCapture();
      if (!_disposed && current().activity == NanoActivity.listening) {
        current().setListening(false);
        current().reportStatus('Dictado detenido.');
      }
    }
    await stopReading();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !conversation.isActive) {
      unawaited(stop());
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(stop().whenComplete(conversation.dispose));
  }
}
