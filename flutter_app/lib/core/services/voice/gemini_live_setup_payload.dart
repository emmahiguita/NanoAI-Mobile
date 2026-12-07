// gemini_live_setup_payload.dart — Constructor del payload `setup` para Gemini Live.
//
// QUÉ HACE:
// Genera el mapa JSON inicial de configuración del WebSocket `BidiGenerateContent`
// (modelo, voz, herramientas de dispositivo, VAD automático y handle de reanudación).
//
// CÓMO FUNCIONA:
// Normaliza `systemInstruction` y `resumptionHandle` para construir una estructura
// limpia sin duplicar lógica dentro de `GeminiLiveClient`.
//
// POR QUÉ EXISTE:
// Mantiene `gemini_live_client.dart` por debajo de 200 líneas (SRP).
library;

import 'voice_agent_tools.dart';

const String _defaultGeminiLivePrompt =
    'Eres Nano, un asistente de voz natural, cercano y ágil en español. '
    'Responde de forma conversacional, directa y humana, sin Markdown ni listas largas. '
    'Puedes abrir/cerrar cualquier app, navegar en pantalla (leer, tocar, escribir, deslizar, atrás, inicio), '
    'ver la pantalla en tiempo real con toggle_screen_vision si te piden mirar o guiar, '
    'enviar mensajes en WhatsApp/Telegram con confirmación, controlar música/volumen/linterna/batería/alarmas/portapapeles y buscar en internet.';

/// Construye el payload `setup` inicial para abrir o reanudar una sesión Gemini Live.
Map<String, dynamic> buildGeminiLiveSetupPayload({
  required String model,
  required String voiceName,
  required bool enableDeviceTools,
  String? systemInstruction,
  String? resumptionHandle,
}) {
  final prompt = systemInstruction?.trim().isNotEmpty == true
      ? systemInstruction!.trim()
      : _defaultGeminiLivePrompt;
  final cleanHandle = resumptionHandle?.trim();
  return {
    'setup': {
      'model': model,
      if (enableDeviceTools) 'tools': VoiceAgentTools.declarations,
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          'voiceConfig': {
            'prebuiltVoiceConfig': {'voiceName': voiceName},
          },
        },
      },
      'systemInstruction': {
        'parts': [
          {'text': prompt},
        ],
      },
      'inputAudioTranscription': {},
      'outputAudioTranscription': {},
      'contextWindowCompression': {'slidingWindow': {}},
      'sessionResumption': {
        if (cleanHandle != null && cleanHandle.isNotEmpty) 'handle': cleanHandle,
      },
      'realtimeInputConfig': {
        'automaticActivityDetection': {
          'disabled': false,
          'startOfSpeechSensitivity': 'START_SENSITIVITY_HIGH',
          'endOfSpeechSensitivity': 'END_SENSITIVITY_LOW',
          'prefixPaddingMs': 300,
          'silenceDurationMs': 1200,
        },
      },
    },
  };
}
