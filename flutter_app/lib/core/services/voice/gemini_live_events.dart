import 'dart:convert';
import 'dart:typed_data';

/// Eventos tipados emitidos por una sesión WebSocket de Gemini Multimodal Live API.
///
/// QUÉ HACE:
/// Modela los eventos de audio, transcripción, herramientas, interrupciones y continuidad
/// de sesión (`sessionResumptionUpdate` y `goAway`) del protocolo `BidiGenerateContent`.
///
/// CÓMO FUNCIONA:
/// [parseGeminiLiveMessage] decodifica cada paquete JSON del WebSocket en una lista de
/// eventos inmutables para que [LiveVoiceSession] reaccione sin acoplarse al formato crudo.
///
/// POR QUÉ EXISTE:
/// Permite reanudar sesiones largas (> 10 min) y reconectar proactivamente ante `goAway`.
sealed class GeminiLiveEvent {
  const GeminiLiveEvent();
}

class GeminiLiveSetupComplete extends GeminiLiveEvent {
  const GeminiLiveSetupComplete();
}

class GeminiLiveAudioChunk extends GeminiLiveEvent {
  const GeminiLiveAudioChunk(this.pcm24k);
  final Uint8List pcm24k;
}

class GeminiLiveTranscript extends GeminiLiveEvent {
  const GeminiLiveTranscript({required this.text, required this.isUser});
  final String text;
  final bool isUser;
}

class GeminiLiveInterrupted extends GeminiLiveEvent {
  const GeminiLiveInterrupted();
}

class GeminiLiveTurnComplete extends GeminiLiveEvent {
  const GeminiLiveTurnComplete();
}

class GeminiLiveToolCall extends GeminiLiveEvent {
  const GeminiLiveToolCall(this.functionCalls);
  final List<Map<String, dynamic>> functionCalls;
}

/// Actualización del handle oficial para reanudar la conversación tras reconectar.
class GeminiLiveSessionResumptionUpdate extends GeminiLiveEvent {
  const GeminiLiveSessionResumptionUpdate({
    required this.newHandle,
    required this.resumable,
  });
  final String? newHandle;
  final bool resumable;
}

/// Aviso anticipado del servidor antes de cerrar el WebSocket (~10 min de vida).
class GeminiLiveGoAway extends GeminiLiveEvent {
  const GeminiLiveGoAway({required this.timeLeft});
  final String timeLeft;
}

class GeminiLiveError extends GeminiLiveEvent {
  const GeminiLiveError(this.message);
  final String message;
}

/// Decodifica mensajes del protocolo `BidiGenerateContent` en eventos tipados.
List<GeminiLiveEvent> parseGeminiLiveMessage(dynamic raw) {
  final text = raw is String ? raw : utf8.decode(raw as List<int>);
  final json = jsonDecode(text) as Map<String, dynamic>;
  final out = <GeminiLiveEvent>[];

  if (json.containsKey('setupComplete')) {
    out.add(const GeminiLiveSetupComplete());
  }

  final resumption = json['sessionResumptionUpdate'] as Map<String, dynamic>?;
  if (resumption != null) {
    final handle = resumption['newHandle']?.toString().trim();
    out.add(
      GeminiLiveSessionResumptionUpdate(
        newHandle: (handle != null && handle.isNotEmpty) ? handle : null,
        resumable: resumption['resumable'] == true,
      ),
    );
  }

  final goAway = json['goAway'] as Map<String, dynamic>?;
  if (goAway != null) {
    out.add(GeminiLiveGoAway(timeLeft: goAway['timeLeft']?.toString() ?? ''));
  }

  final toolCall = json['toolCall'] as Map<String, dynamic>?;
  if (toolCall != null) {
    final calls = (toolCall['functionCalls'] as List?)
        ?.whereType<Map<String, dynamic>>()
        .toList();
    if (calls != null && calls.isNotEmpty) out.add(GeminiLiveToolCall(calls));
  }

  final server = json['serverContent'] as Map<String, dynamic>?;
  if (server == null) return out;

  if (server['interrupted'] == true) out.add(const GeminiLiveInterrupted());

  final inTx = (server['inputTranscription'] as Map?)?['text'] as String?;
  if (inTx != null && inTx.isNotEmpty) {
    out.add(GeminiLiveTranscript(text: inTx, isUser: true));
  }
  final outTx = (server['outputTranscription'] as Map?)?['text'] as String?;
  if (outTx != null && outTx.isNotEmpty) {
    out.add(GeminiLiveTranscript(text: outTx, isUser: false));
  }

  final parts = (server['modelTurn'] as Map?)?['parts'] as List?;
  if (parts != null) {
    for (final part in parts) {
      final inline = (part as Map?)?['inlineData'] as Map?;
      final b64 = inline?['data'] as String?;
      if (b64 != null && b64.isNotEmpty) {
        out.add(GeminiLiveAudioChunk(base64Decode(b64)));
      }
    }
  }
  if (server['turnComplete'] == true) out.add(const GeminiLiveTurnComplete());
  return out;
}
