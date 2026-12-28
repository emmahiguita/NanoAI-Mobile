import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/settings_provider.dart';
import '../../nano_everywhere/nano_assistant_voice_selector.dart';
import '../../nano_everywhere/nano_voice_wave.dart';
import '../../nano_everywhere/omnivoice_preference.dart';

/// Barra de estado y control de voz en vivo con botón de activar/silenciar audio.
///
/// QUÉ HACE:
/// Muestra la onda acústica en tiempo real, el texto de estado, el selector de timbre,
/// el interruptor instantáneo de salida de audio (`voiceEnabled`) y el botón de cierre.
class ChatLiveVoiceBar extends ConsumerStatefulWidget {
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
  ConsumerState<ChatLiveVoiceBar> createState() => _ChatLiveVoiceBarState();
}

class _ChatLiveVoiceBarState extends ConsumerState<ChatLiveVoiceBar> {
  final _omniPref = OmniVoicePreference();

  @override
  void dispose() {
    _omniPref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final audioOn = ref.watch(settingsProvider.select((s) => s.voiceEnabled));
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          NanoVoiceWave(audioLevel: widget.audioLevel),
          const SizedBox(width: 6),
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
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: audioOn ? 'Silenciar audio de Nano' : 'Activar audio de Nano',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () => ref.read(settingsProvider.notifier).toggleVoiceEnabled(),
            icon: Icon(
              audioOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: audioOn ? scheme.primary : scheme.onSurfaceVariant,
              size: 17,
            ),
          ),
          const SizedBox(width: 2),
          NanoAssistantVoiceSelector(preference: _omniPref, busy: false),
          const SizedBox(width: 2),
          IconButton(
            tooltip: 'Detener voz',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: widget.onStop,
            icon: Icon(Icons.stop_circle_rounded, color: scheme.error, size: 18),
          ),
        ],
      ),
    );
  }
}
