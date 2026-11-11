// automation_agent_header.dart — Cabecera principal con acciones superiores e Historial.
// La botonera pasa a una fila propia cuando el título necesita más espacio.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import '../../../chat/nano_everywhere/nano_floating_wrapper.dart';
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

    final actions = <Widget>[
      if (onVoiceOutputTap != null)
        AutomationHeaderAction(
          label: isVoiceOutputEnabled
              ? 'Silenciar salida de voz'
              : 'Activar salida de voz',
          actionType: AutomationHeaderActionType.voice,
          active: isVoiceOutputEnabled,
          muted: !isVoiceOutputEnabled,
          onTap: onVoiceOutputTap,
        ),
      if (onConversationTap != null)
        AutomationHeaderAction(
          label: isConversationActive
              ? 'Detener conversación por voz'
              : 'Iniciar conversación por voz',
          actionType: AutomationHeaderActionType.mic,
          active: isConversationActive,
          onTap: isRunning && !isConversationActive ? null : onConversationTap,
        ),
      if (onDevTap != null)
        AutomationHeaderAction(
          label: 'Herramientas técnicas',
          actionType: AutomationHeaderActionType.devTools,
          onTap: onDevTap,
        ),
      AutomationHeaderAction(
        label: 'Abrir asistente Nano Búho',
        actionType: AutomationHeaderActionType.assistant,
        onTap: () => NanoFloatingWrapper.expand(),
      ),
      if (onHistoryTap != null)
        AutomationHeaderAction(
          label: 'Historial',
          actionType: AutomationHeaderActionType.history,
          onTap: onHistoryTap,
        ),
    ];

    final toolbar = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );

    return Semantics(
      header: true,
      child: NanoDrawerHeader(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(22) / 22;
            final isNarrow = constraints.maxWidth < 560 * scale.clamp(1.0, 3.0);
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [identity, const SizedBox(height: 6), toolbar],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: identity),
                const SizedBox(width: 12),
                Flexible(child: toolbar),
              ],
            );
          },
        ),
      ),
    );
  }
}
