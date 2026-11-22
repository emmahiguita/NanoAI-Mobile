// chat_progressive_reveal.dart — Emisión progresiva de texto para respuestas no-SSE.
// QUÉ HACE: Aplica animación de escritura fluida (streaming visual) a respuestas recibidas
//           en bloque desde APIs REST (OpenAI, Claude, Gemini, DeepSeek), Browser AI o rutas rápidas.
// CÓMO FUNCIONA: Divide el texto por palabras/fragmentos adaptativos (~22ms por paso) respetando
//                cancelación de turno y acotando la duración total (~0.45s a ~1.8s) para que
//                respuestas largas se sientan ágiles y nunca lentas.
// POR QUÉ: Garantiza coherencia visual de escritura viva en todos los backends del Chat.
library;

import 'dart:async';
import 'dart:math' as math;

import 'chat_action_listener.dart';
import 'chat_stream_session.dart';

/// Reproduce progresivamente un texto completo a través de `onStreamingText`.
abstract final class ChatProgressiveReveal {
  /// Emite [fullText] en pasos suaves antes de consolidar el mensaje definitivo.
  ///
  /// Retorna `true` si completó la emisión sin cancelarse ni desmontarse.
  static Future<bool> streamText({
    required String fullText,
    required int generationId,
    required bool Function() isMounted,
    required ChatStreamSession streamSession,
    required ChatActionListener listener,
  }) async {
    final text = fullText.trim();
    if (text.length < 18) return true;

    const frameDelay = Duration(milliseconds: 22);
    const maxSteps = 72;
    final minCharsPerStep = math.max(3, (text.length / maxSteps).ceil());

    var cursor = 0;
    while (cursor < text.length) {
      if (!streamSession.isGenerationCurrent(generationId, isMounted())) {
        return false;
      }

      var next = math.min(text.length, cursor + minCharsPerStep);
      // Ajusta al siguiente espacio cercano para evitar cortar palabras bruscamente.
      if (next < text.length) {
        final lookAheadLimit = math.min(text.length, next + 8);
        final spaceIdx = text.indexOf(' ', next);
        if (spaceIdx != -1 && spaceIdx <= lookAheadLimit) {
          next = spaceIdx + 1;
        }
      }

      cursor = next;
      listener.onStreamingText(text.substring(0, cursor));
      if (cursor < text.length) {
        await Future<void>.delayed(frameDelay);
      }
    }

    return streamSession.isGenerationCurrent(generationId, isMounted());
  }
}
