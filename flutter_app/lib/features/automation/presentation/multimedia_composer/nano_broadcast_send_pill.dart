// nano_broadcast_send_pill.dart — Píldora animada de audio/envío para Difusión (< 80 líneas).
// QUÉ HACE: Muestra micrófono cuando el borrador está vacío y botón Enviar al haber contenido.
// CÓMO FUNCIONA: Usa AnimatedSwitcher con escala y fade, respetando disableAnimationsOf.
// POR QUÉ: Iguala el acabado iOS Liquid Glass de conversación sin sobrecargar action_bar.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_motion.dart';
import '../automation_visual_theme.dart';
import '../messaging_center/messaging_chat_composer_controls.dart';

class NanoBroadcastSendPill extends StatelessWidget {
  const NanoBroadcastSendPill({
    super.key,
    required this.canSend,
    required this.busy,
    required this.onSend,
    required this.onAudio,
  });

  final bool canSend;
  final bool busy;
  final VoidCallback? onSend;
  final VoidCallback onAudio;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      decoration: BoxDecoration(
        color: visual.isDark
            ? visual.resolvedColors.surfaceVariant.withValues(alpha: 0.35)
            : visual.resolvedColors.surface.withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: visual.outline.withValues(alpha: 0.25),
          width: 0.6,
        ),
      ),
      child: AnimatedSwitcher(
        duration: reduced ? Duration.zero : NanoMotionDurations.quick,
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim,
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: (canSend || busy)
            ? MessagingChatSendButton(
                key: const ValueKey('send'),
                onSend: onSend,
                busy: busy,
                subdued: !canSend,
                size: 32,
              )
            : IconButton(
                key: const ValueKey('audio'),
                tooltip: 'Adjuntar audio',
                onPressed: busy ? null : onAudio,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  CupertinoIcons.mic,
                  size: 18,
                  color: visual.textMuted,
                ),
              ),
      ),
    );
  }
}
