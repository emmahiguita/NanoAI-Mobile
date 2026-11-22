import 'package:flutter/material.dart';

import 'nano_assistant_conversation.dart';
import 'nano_assistant_voice.dart';
import 'nano_assistant_voice_selector.dart';
import 'nano_voice_wave.dart';

/// Separa iniciar, interrumpir y salir del botón de dictado.
class NanoAssistantConversationControls extends StatelessWidget {
  const NanoAssistantConversationControls({
    super.key,
    required this.voice,
    required this.busy,
  });

  final NanoAssistantVoice voice;
  final bool busy;

  /// Mantiene acciones accesibles con poco ancho o texto ampliado.
  @override
  Widget build(BuildContext context) {
    final conversation = voice.conversation;
    if (!conversation.isActive) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            onPressed: busy || conversation.isFinishing
                ? null
                : voice.startConversation,
            icon: const Icon(Icons.record_voice_over_outlined, size: 16),
            label: const Text('Conversar por voz'),
          ),
          Tooltip(
            message:
                'Usa el servicio de voz por internet para leer las respuestas.',
            child: FilterChip(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              labelStyle: const TextStyle(fontSize: 11),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: const Text('Voz en línea'),
              selected: conversation.voicePreference.value == true,
              onSelected: busy || conversation.voicePreference.value == null
                  ? null
                  : conversation.voicePreference.select,
            ),
          ),
          NanoAssistantVoiceSelector(
            preference: conversation.omniVoice,
            busy: busy,
          ),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        NanoVoiceWave(audioLevel: conversation.liveAudioLevel),
        if (conversation.phase == NanoVoiceConversationPhase.speaking)
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12),
            ),
            onPressed: conversation.interrupt,
            icon: const Icon(Icons.mic_none_rounded, size: 16),
            label: const Text('Interrumpir'),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(fontSize: 12),
          ),
          onPressed: conversation.stop,
          icon: const Icon(Icons.stop_rounded, size: 16),
          label: const Text('Salir de voz'),
        ),
      ],
    );
  }
}
