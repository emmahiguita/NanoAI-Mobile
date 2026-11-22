import '../../services/nano_runtime_api.dart';
import 'gemini_live_client.dart';
import 'live_audio_channel.dart';
import 'live_voice_session.dart';

/// Construye sesiones de voz bidireccional Gemini Live conectadas al runtime nativo.
abstract final class LiveVoiceFactory {
  static LiveVoiceSession create({
    required String geminiApiKey,
    String voiceName = 'Aoede',
    String? systemInstruction,
  }) {
    final audio = LiveAudioChannel(
      requestPermissions: NanoRuntimeApi.instance.requestRuntimePermissions,
    );
    final client = GeminiLiveClient(
      apiKey: geminiApiKey,
      voiceName: voiceName,
      systemInstruction: systemInstruction,
    );
    return LiveVoiceSession(audio: audio, client: client);
  }
}
