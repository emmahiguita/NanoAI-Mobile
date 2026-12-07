import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_transcript_rescorer.dart';

/// Pruebas unitarias de `VoiceTranscriptRescorer` (N-Best, sesgo y fonética).
///
/// QUÉ HACE: verifica que hipótesis STT secundarias y errores fonéticos sobre
/// contactos reales se resuelvan sin perder el resto de la orden hablada.
/// CÓMO FUNCIONA: ejercita `buildBiasingHints`, `pickBestHypothesis` y
/// `refineTranscript` con vocabulario simulado de Nano y contactos.
/// POR QUÉ EXISTE: asegura precisión de escucha sin depender de canal Android.
void main() {
  group('VoiceTranscriptRescorer', () {
    test('pickBestHypothesis elige hipótesis #2 con contacto Benboki sobre #1', () {
      final best = VoiceTranscriptRescorer.pickBestHypothesis(
        [
          'abre el chat de ven boqui',
          'abre el chat de benboki',
          'abre el chat de ben boki',
        ],
        const ['Benboki', 'Emmanuel Higuita'],
      );
      expect(best, 'abre el chat de benboki');
    });

    test('refineTranscript corrige aproximación fonética sin dañar el resto', () {
      final fixed = VoiceTranscriptRescorer.refineTranscript(
        've al chat de ven boqui en whatsapp',
        const ['Benboki', 'Emmanuel Higuita'],
      );
      expect(fixed, 've al chat de Benboki en whatsapp');
    });

    test('buildBiasingHints respeta límite de 50 pistas e incluye contactos y Nano', () {
      final extra = [for (var i = 0; i < 60; i++) 'Contacto Extra $i'];
      final hints = VoiceTranscriptRescorer.buildBiasingHints(contactNames: extra);
      expect(hints.length, 50);
      expect(hints, contains('WhatsApp'));
      expect(hints, contains('Navegador'));
      expect(hints, contains('Emmanuel Higuita'));
      expect(hints, contains('Contacto Extra 0'));
    });
  });
}
