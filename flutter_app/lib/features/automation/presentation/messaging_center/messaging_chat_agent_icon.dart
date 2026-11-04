import 'package:flutter/material.dart';
import '../../../../core/widgets/navigation/nano_owl_vector_icon.dart';

/// Marca de Nano y accion disponible para el agente de una conversacion.
class MessagingChatAgentIcon extends StatelessWidget {
  const MessagingChatAgentIcon({super.key, required this.active});

  final bool active;

  /// Distingue pausar y reactivar con una figura, ademas del color del tema.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = active ? colors.primary : colors.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NanoOwlVectorIcon(width: 20, height: 17, color: color),
        const SizedBox(width: 2),
        Icon(
          active ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 12,
          color: color,
        ),
      ],
    );
  }
}
