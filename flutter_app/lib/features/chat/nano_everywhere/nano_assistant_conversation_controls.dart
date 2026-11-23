import 'package:flutter/material.dart';

import 'nano_assistant_conversation.dart';
import 'nano_assistant_voice.dart';
import 'nano_assistant_voice_selector.dart';
import 'nano_voice_wave.dart';

/// Barra compacta y monocroma de controles de voz para Búho AI.
///
/// - QUÉ HACE: Agrupa iniciar conversación, alternar voz en línea y elegir perfil
///   en una sola fila compacta sin bordes de color ni ruido visual.
/// - CÓMO FUNCIONA: Usa píldoras minimalistas [InkWell] con densidad reducida.
/// - POR QUÉ: Aprovecha el espacio vertical del panel y conserva estética ejecutiva.
class NanoAssistantConversationControls extends StatelessWidget {
  const NanoAssistantConversationControls({
    super.key,
    required this.voice,
    required this.busy,
  });

  final NanoAssistantVoice voice;
  final bool busy;

  /// Píldora compacta monocroma sin bordes coloreados para acciones de voz.
  Widget _pill({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool selected = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final fg = onTap == null
        ? colors.onSurfaceVariant.withValues(alpha: 0.45)
        : selected
        ? colors.onSurface
        : colors.onSurfaceVariant;
    final bg = colors.onSurface.withValues(alpha: selected ? 0.13 : 0.06);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mantiene acciones accesibles en una sola fila limpia y desplazable si falta ancho.
  @override
  Widget build(BuildContext context) {
    final conversation = voice.conversation;
    if (!conversation.isActive) {
      final online = conversation.voicePreference.value == true;
      final canToggleOnline =
          !busy && conversation.voicePreference.value != null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pill(
                context: context,
                icon: Icons.record_voice_over_outlined,
                label: 'Hablar',
                onTap: busy || conversation.isFinishing
                    ? null
                    : voice.startConversation,
              ),
              const SizedBox(width: 6),
              Tooltip(
                message:
                    'Usa el servicio de voz por internet para leer las respuestas.',
                child: _pill(
                  context: context,
                  icon: online
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  label: 'En línea',
                  selected: online,
                  onTap: canToggleOnline
                      ? () => conversation.voicePreference.select(!online)
                      : null,
                ),
              ),
              const SizedBox(width: 6),
              NanoAssistantVoiceSelector(
                preference: conversation.omniVoice,
                busy: busy,
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          NanoVoiceWave(audioLevel: conversation.liveAudioLevel),
          if (conversation.phase == NanoVoiceConversationPhase.speaking)
            _pill(
              context: context,
              icon: Icons.mic_none_rounded,
              label: 'Interrumpir',
              onTap: conversation.interrupt,
            ),
          _pill(
            context: context,
            icon: Icons.stop_rounded,
            label: 'Salir',
            selected: true,
            onTap: conversation.stop,
          ),
        ],
      ),
    );
  }
}
