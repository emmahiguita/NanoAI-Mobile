part of 'chat_voice_coordinator.dart';

// chat_voice_live_helpers.part.dart — Selección de proveedor TTS/Live para ChatVoiceCoordinator.
//
// QUÉ HACE:
// Resuelve el perfil OmniVoice, sintetiza con OmniVoice / OpenAI Neural TTS o
// Android TTS, y obtiene la clave de Gemini para sesiones full-duplex.
//
// CÓMO FUNCIONA:
// Extiende [ChatVoiceCoordinator] manteniendo el archivo `chat_voice_live.part.dart`
// por debajo de 200 líneas (SRP).

extension ChatVoiceLiveHelpersExtension on ChatVoiceCoordinator {
  /// Indica si el usuario seleccionó un perfil de voz clonada OmniVoice.
  Future<bool> hasSelectedOmniVoiceProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString('nano_omnivoice_profile_id')?.trim() ?? '';
      return id.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Sintetiza con el perfil OmniVoice seleccionado o cae a OpenAI/Android TTS.
  Future<bool> speakOmniVoiceOrFallback(String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final profileId = prefs.getString('nano_omnivoice_profile_id')?.trim();
      final serverUrl =
          prefs.getString('nano_omnivoice_server_url')?.trim() ??
          'http://127.0.0.1:3900';
      if (profileId != null && profileId.isNotEmpty) {
        final client = OmniVoiceClient(baseUrl: serverUrl);
        final backend = OmniVoiceSynthesisBackend(
          client: client,
          profileIdProvider: () => profileId,
          fallback: _synthesis,
          rmsOut: liveAudioLevel,
        );
        _activeOmniBackend = backend;
        liveStatusText.value = 'Respondiendo con OmniVoice…';
        try {
          return await backend.speakAndWait(text, onlineVoice: true);
        } finally {
          if (identical(_activeOmniBackend, backend)) {
            _activeOmniBackend = null;
          }
          client.dispose();
        }
      }
    } catch (_) {}
    return speakNaturalOrSystemFallback(text);
  }

  /// Sintetiza con voz neural OpenAI TTS si hay clave; si no, usa Android TTS.
  Future<bool> speakNaturalOrSystemFallback(String text) async {
    final openAiTts = _activeOpenAiSpeech ??= OpenAiSpeechSynthesisBackend(
      fallback: _synthesis,
      rmsOut: liveAudioLevel,
    );
    return openAiTts.speakAndWait(text, onlineVoice: true);
  }

  /// Resuelve la API key de Gemini desde el almacén cifrado de la plataforma.
  Future<String?> resolveGeminiApiKey() async {
    try {
      final key = await ApiProviderSettingsStore.shared.readApiKey(
        ApiProviderKind.gemini,
      );
      final trimmed = key?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }
}
