import 'package:flutter/material.dart';

import '../../nano_everywhere/nano_assistant_voice_selector.dart';
import '../../nano_everywhere/nano_voice_wave.dart';
import '../../nano_everywhere/omnivoice_preference.dart';

/// Barra de estado y control de voz en vivo para el compositor del Chat.
class ChatLiveVoiceBar extends StatefulWidget {
  const ChatLiveVoiceBar({
    super.key,
    required this.audioLevel,
    required this.statusText,
    required this.isConversationActive,
    required this.onStop,
  });

  final ValueNotifier<double> audioLevel;
  final ValueNotifier<String> statusText;
  final bool isConversationActive;
  final VoidCallback onStop;

  @override
  State<ChatLiveVoiceBar> createState() => _ChatLiveVoiceBarState();
}

class _ChatLiveVoiceBarState extends State<ChatLiveVoiceBar> {
  final _omniPref = OmniVoicePreference();

  @override
  void dispose() {
    _omniPref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          NanoVoiceWave(audioLevel: widget.audioLevel),
          const SizedBox(width: 8),
          Expanded(
            child: ValueListenableBuilder<String>(
              valueListenable: widget.statusText,
              builder: (_, text, __) => Text(
                text.isEmpty
                    ? (widget.isConversationActive
                        ? 'Escuchando en vivo…'
                        : 'Dictando por voz…')
                    : text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          const SizedBox(width: 6),
          NanoAssistantVoiceSelector(preference: _omniPref, busy: false),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Detener voz',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: widget.onStop,
            icon: Icon(Icons.stop_circle_rounded, color: scheme.error, size: 20),
          ),
        ],
      ),
    );
  }
}
