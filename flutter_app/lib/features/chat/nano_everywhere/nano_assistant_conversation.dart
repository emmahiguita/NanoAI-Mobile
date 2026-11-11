import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../automation/engine/voice/voice_backends.dart';
import '../../automation/engine/voice/voice_runtime.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart';
import 'nano_turn_receipt.dart';
import 'nano_voice_preference.dart';

enum NanoVoiceConversationPhase { idle, listening, thinking, speaking }

/// Conversación explícita del Búho. Dictar en el editor sigue siendo otro flujo.
class NanoAssistantConversation extends ChangeNotifier {
  NanoAssistantConversation(this.current, VoiceSessionManager? session)
    : _ownsSession = session == null,
      _session =
          session ??
          VoiceSessionManager(
            recognition: const AndroidSpeechRecognitionBackend(),
            synthesis: AndroidSpeechSynthesisBackend(),
            resolveGoal: (_) async => null,
          ) {
    voicePreference.addListener(notifyListeners);
  }

  final NanoAiController Function() current;
  final VoiceSessionManager _session;
  final bool _ownsSession;
  final voicePreference = NanoVoicePreference();
  final _owner = Object();
  NanoAiController? _controller;
  bool _active = false, _disposed = false;
  String? lastTranscript;
  Future<void>? _interruption;
  NanoVoiceConversationPhase phase = NanoVoiceConversationPhase.idle;

  bool get isActive => _active;
  bool get isFinishing => !_active && _controller != null;

  /// Un bucle posee escucha, consulta y respuesta hasta finalizar o cancelar.
  Future<void> start() async {
    if (_disposed || _controller != null) return;
    final controller = current();
    if (controller.isDisposed || controller.isBusy) return;
    final provider = controller.providers
        .where((provider) => provider.supportsProgrammaticQuery)
        .firstOrNull;
    _controller = controller;
    _active = true;
    lastTranscript = null;
    final onDevice = provider?.isOnDevice?.call();
    final history = <Map<String, String>>[];
    var retrying = false;
    try {
      while (_current(controller)) {
        _setPhase(NanoVoiceConversationPhase.listening);
        controller.setListening(true);
        controller.reportStatus(
          retrying ? 'No entendí. Puedes repetir…' : 'Escuchando…',
        );
        final heard = await _session.pushToTalk(
          owner: _owner,
          resolveGoal: false,
        );
        if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
        controller.setListening(false);
        final text = heard?.transcript.trim() ?? '';
        if (text.isEmpty) {
          if (history.isNotEmpty && !retrying) {
            retrying = true;
            continue;
          }
          controller.reportStatus(
            'No se reconoció voz. Revisa el micrófono o vuelve a conversar.',
          );
          break;
        }
        if (provider?.isOnDevice?.call() != onDevice) {
          controller.reportStatus(
            'Cambió el destino de la consulta. Inicia otra sesión de voz.',
          );
          break;
        }
        retrying = false;
        lastTranscript = text;
        _setPhase(NanoVoiceConversationPhase.thinking);
        final result = await controller.submit(
          text,
          selectedIds: provider == null ? const [] : [provider.id],
          voice: (owner: _owner, history: jsonEncode(history)),
        );
        if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
        if (result.outcome != NanoTurnOutcome.answered ||
            result.text.trim().isEmpty) {
          break;
        }
        history.add({'usuario': _short(text), 'nano': _short(result.text)});
        if (history.length > 2) history.removeAt(0);

        _setPhase(NanoVoiceConversationPhase.speaking);
        controller.reportStatus('Nano está respondiendo…');
        final spoken = await _session.speakToCompletion(
          result.text,
          owner: _owner,
          onlineVoice: voicePreference.value == true,
        );
        final interrupted = _interruption;
        if (interrupted != null) {
          await interrupted;
          _interruption = null;
          if (_current(controller)) continue;
        }
        if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
        if (!spoken) {
          controller.reportStatus(
            'La respuesta quedó escrita. No se completó la lectura.',
          );
          break;
        }
      }
    } on Object {
      if (_current(controller)) {
        controller.reportStatus('La conversación se interrumpió.');
      }
    } finally {
      await _session.stop(owner: _owner);
      if (!controller.isDisposed &&
          controller.activity == NanoActivity.listening) {
        controller.setListening(false);
      }
      _active = false;
      _controller = null;
      _interruption = null;
      _setPhase(NanoVoiceConversationPhase.idle);
    }
  }

  /// Si Nano está hablando, corta ese audio y el bucle vuelve a escuchar.
  Future<void> interrupt() async {
    if (!_active ||
        phase != NanoVoiceConversationPhase.speaking ||
        !_session.isOwnedBy(_owner) ||
        _interruption != null) {
      return;
    }
    final stopping = _session.stop(owner: _owner);
    _interruption = stopping;
    await stopping;
  }

  /// Invalida primero el turno, cancela el modelo propio y libera el micrófono.
  Future<void> stop() async {
    if (!_active) return;
    _active = false;
    lastTranscript = null;
    final controller = _controller;
    if (controller != null && !controller.isDisposed) {
      controller.cancelVoiceQuery(_owner);
      if (controller.activity == NanoActivity.listening) {
        controller.setListening(false);
      }
      controller.reportStatus('Conversación por voz detenida.');
    }
    _setPhase(NanoVoiceConversationPhase.idle);
    await _session.stop(owner: _owner);
  }

  bool _current(NanoAiController controller) =>
      !_disposed &&
      _active &&
      !controller.isDisposed &&
      identical(current(), controller);

  void _setPhase(NanoVoiceConversationPhase next) {
    phase = next;
    if (!_disposed) notifyListeners();
  }

  static String _short(String value) =>
      value.length > 700 ? value.substring(0, 700) : value;

  @override
  void dispose() {
    _disposed = true;
    voicePreference.dispose();
    unawaited(
      stop().whenComplete(() async {
        if (_ownsSession) await _session.dispose();
      }),
    );
    super.dispose();
  }
}
