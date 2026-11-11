import 'package:flutter/material.dart';

import 'nano_assistant_conversation.dart';
import 'nano_assistant_voice.dart';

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
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            onPressed: busy || conversation.isFinishing
                ? null
                : voice.startConversation,
            icon: const Icon(Icons.record_voice_over_outlined, size: 18),
            label: const Text('Conversar por voz'),
          ),
          Tooltip(
            message:
                'Usa el servicio de voz por internet para leer las respuestas.',
            child: FilterChip(
              label: const Text('Voz en línea'),
              selected: conversation.voicePreference.value == true,
              onSelected: busy || conversation.voicePreference.value == null
                  ? null
                  : conversation.voicePreference.select,
            ),
          ),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      children: [
        if (conversation.phase == NanoVoiceConversationPhase.speaking)
          TextButton.icon(
            onPressed: conversation.interrupt,
            icon: const Icon(Icons.mic_none_rounded, size: 18),
            label: const Text('Interrumpir'),
          ),
        TextButton.icon(
          onPressed: conversation.stop,
          icon: const Icon(Icons.stop_rounded, size: 18),
          label: const Text('Salir de voz'),
        ),
      ],
    );
  }
}
