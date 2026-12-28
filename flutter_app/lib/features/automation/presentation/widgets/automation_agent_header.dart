// automation_agent_header.dart — Cabecera principal de Inicio con Historial.
// La botonera pasa a una fila propia cuando el título necesita más espacio.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import '../../domain/automation_policy.dart';
import 'automation_header_action.dart';
import 'automation_header_identity.dart';

class AgentHeaderWidget extends StatelessWidget {
  const AgentHeaderWidget({
    super.key,
    required this.mode,
    required this.onModeTap,
    this.onDevTap,
    this.onVoiceOutputTap,
    this.isVoiceOutputEnabled = false,
    this.onConversationTap,
    this.isConversationActive = false,
    this.isRunning = false,
    this.onHistoryTap,
  });

  final AgentAutomationMode mode;
  final VoidCallback onModeTap;
  final VoidCallback? onDevTap,
      onVoiceOutputTap,
      onConversationTap,
      onHistoryTap;
  final bool isVoiceOutputEnabled, isConversationActive, isRunning;

  /// Aloja el drawer y distribuye los controles según el ancho restante.
  @override
  Widget build(BuildContext context) {
    final identity = AutomationHeaderIdentity(
      mode: mode,
      onModeTap: onModeTap,
      running: isRunning,
    );

    // Restaura acceso visible al Asistente de Voz y salida hablada junto a Historial.
    final actions = <Widget>[
      if (onConversationTap != null)
        AutomationHeaderAction(
          label: isConversationActive ? 'Detener asistente de voz' : 'Asistente de voz',
          actionType: AutomationHeaderActionType.mic,
          active: isConversationActive,
          onTap: onConversationTap,
        ),
      if (onVoiceOutputTap != null)
        AutomationHeaderAction(
          label: isVoiceOutputEnabled ? 'Silenciar voz' : 'Activar voz de respuestas',
          actionType: AutomationHeaderActionType.voice,
          active: isVoiceOutputEnabled,
          muted: !isVoiceOutputEnabled,
          onTap: onVoiceOutputTap,
        ),
      if (onHistoryTap != null)
        AutomationHeaderAction(
          label: 'Historial',
          actionType: AutomationHeaderActionType.history,
          onTap: onHistoryTap,
        ),
    ];

    final toolbar = Wrap(
      spacing: 2,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );

    return Semantics(
      header: true,
      child: NanoDrawerHeader(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(22) / 22;
            // Mantiene título y acciones en una sola fila en teléfonos estándar (>= 280dp).
            final isNarrow = constraints.maxWidth < 280 * scale.clamp(1.0, 1.8);
            final isWide = constraints.maxWidth >= 600;
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [identity, const SizedBox(height: 4), toolbar],
              );
            }

            // Sin Flexible alrededor de toolbar: evita que RenderFlex reparta 50/50
            // con Expanded y deje los iconos flotando a mitad de la pantalla en PC/tablet.
            return Padding(
              padding: EdgeInsets.only(
                top: isWide ? 10 : 0,
                bottom: isWide ? 8 : 0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 12),
                  toolbar,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
