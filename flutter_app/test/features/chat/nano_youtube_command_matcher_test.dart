import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_action_models.dart';
import 'package:nanoai/features/chat/application/nano_youtube_command_matcher.dart';
import 'package:nanoai/features/chat/nano_everywhere/nano_voice_command_classifier.dart';

void main() {
  group('NanoYouTubeCommandMatcher — QA estilo Alexa', () {
    test('enruta cualquier canción con frases naturales a playVideo', () {
      final cases = <String, String>{
        'pon shakira en youtube': 'shakira',
        'Ponme Bohemian Rhapsody por favor': 'bohemian rhapsody',
        'reproduce la canción de Karol G Provenza en youtube': 'karol g provenza',
        'quiero escuchar Coldplay Viva La Vida': 'coldplay viva la vida',
        'abre youtube y pon Bad Bunny': 'bad bunny',
        'busca en youtube y reproduce Metallica Nothing Else Matters':
            'metallica nothing else matters',
        'dale play a Daft Punk Instant Crush en nano': 'daft punk instant crush',
        'búscame Soda Stereo De Música Ligera en youtube':
            'soda stereo de música ligera',
      };

      for (final entry in cases.entries) {
        expect(
          NanoVoiceCommandClassifier.isActionCommand(entry.key),
          isTrue,
          reason: 'Voz debe clasificar como acción: ${entry.key}',
        );
        final op = NanoYouTubeCommandMatcher.tryMatch(entry.key);
        expect(op, isNotNull, reason: 'Debe reconocer: ${entry.key}');
        expect(op!.kind, VoiceActionKind.playVideo, reason: entry.key);
        expect(op.query, entry.value, reason: entry.key);
      }
    });

    test('distingue búsqueda pura, pausa y apertura de navegador', () {
      final searchOp = NanoYouTubeCommandMatcher.tryMatch(
        'busca en youtube conciertos de jazz',
      );
      expect(searchOp?.kind, VoiceActionKind.searchYouTube);
      expect(searchOp?.query, 'conciertos de jazz');

      expect(
        NanoYouTubeCommandMatcher.tryMatch('pausa la música')?.kind,
        VoiceActionKind.pauseVideo,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('abre el navegador')?.kind,
        VoiceActionKind.openNanoBrowser,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('lee los resultados')?.kind,
        VoiceActionKind.listYouTubeResults,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('qué canciones ves')?.kind,
        VoiceActionKind.listYouTubeResults,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('baja en youtube')?.query,
        'down',
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('sube en youtube')?.query,
        'up',
      );
      final second = NanoYouTubeCommandMatcher.tryMatch('pon la segunda');
      expect(second?.kind, VoiceActionKind.playVideo);
      expect(second?.query, '#result:2');
      final third = NanoYouTubeCommandMatcher.tryMatch('reproduce el tercero');
      expect(third?.kind, VoiceActionKind.playVideo);
      expect(third?.query, '#result:3');
    });

    test('no secuestra comandos de sistema o mensajería', () {
      expect(
        NanoYouTubeCommandMatcher.tryMatch('pon una alarma a las 7'),
        isNull,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('pon la linterna'),
        isNull,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('pon el volumen al máximo'),
        isNull,
      );
      expect(
        NanoYouTubeCommandMatcher.tryMatch('reproduce el audio de whatsapp'),
        isNull,
      );
    });
  });
}
