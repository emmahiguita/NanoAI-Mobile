part of 'nano_assistant_conversation.dart';

// nano_assistant_tts.part.dart — Selección de motor TTS para respuestas por turnos.
//
// QUÉ HACE:
// Elige entre OmniVoice (si hay perfil clonado), OpenAI Speech o Sherpa/Android TTS
// según la preferencia en línea/offline del usuario.
//
// CÓMO FUNCIONA:
// Reutiliza instancias en caché de `_sherpaTts`, `_omniClient` y `_openAiSpeech`
// propiedad de [NanoAssistantConversation] para evitar recrear clientes en cada turno.
//
// POR QUÉ EXISTE:
// Mantiene `nano_assistant_live.part.dart` por debajo de 200 líneas (SRP).
extension _NanoAssistantTts on NanoAssistantConversation {
  Future<bool> _speakTurnText(String text) async {
    if (LiveAudioChannel.audioOutputMuted.value) return true;
    final online = voicePreference.value != false;
    final androidTts = AndroidSpeechSynthesisBackend();
    // El fallback siempre incluye VITS: con voz online sin key cloud, VITS es la voz
    // neural real (leída automáticamente de disco); Android TTS queda como último
    // recurso dentro del backend sherpa (auditoría: se saltaba VITS y sonaba robótico).
    final fallback = _sherpaTts ??= SherpaTtsSynthesisBackend(
      fallback: androidTts,
      rmsOut: liveAudioLevel,
    );
    final profileId = omniVoice.selectedProfileId;
    if (profileId != null && profileId.isNotEmpty) {
      final url = omniVoice.serverUrl;
      if (_omniClient == null || _omniClientUrl != url) {
        _omniClient?.dispose();
        _omniClient = OmniVoiceClient(baseUrl: url);
        _omniClientUrl = url;
        _omniSynthesis = OmniVoiceSynthesisBackend(
          client: _omniClient!,
          profileIdProvider: () => omniVoice.selectedProfileId,
          fallback: fallback,
          rmsOut: liveAudioLevel,
        );
      }
      return _omniSynthesis!.speakAndWait(text, onlineVoice: online);
    }
    final openAiTts = _openAiSpeech ??= OpenAiSpeechSynthesisBackend(
      fallback: fallback,
      rmsOut: liveAudioLevel,
    );
    return openAiTts.speakAndWait(text, onlineVoice: online);
  }
}
