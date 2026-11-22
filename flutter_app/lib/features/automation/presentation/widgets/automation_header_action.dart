// automation_header_action.dart — Botón de acción superior con CupertinoIcons sin fondo.
// QUÉ HACE: Renderiza los botones de cabecera (voz, mic, herramientas) con área táctil accesible y glifo limpio.
// CÓMO FUNCIONA: Usa CupertinoIcons sin caja de fondo en estado inactivo y realce suave solo cuando está activo.
// POR QUÉ: Diseño sobrio y profesional sin fondos innecesarios en los iconos superiores.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

enum AutomationHeaderActionType { voice, mic, devTools, assistant, history }

class AutomationHeaderAction extends StatelessWidget {
  const AutomationHeaderAction({
    super.key,
    required this.label,
    required this.actionType,
    required this.onTap,
    this.active,
    this.muted = false,
  });

  final String label;
  final AutomationHeaderActionType actionType;
  final VoidCallback? onTap;
  final bool? active;
  final bool muted;

  /// Resuelve el icono sin cambiar el callback ni el estado de la acción.
  IconData _iconData() {
    switch (actionType) {
      case AutomationHeaderActionType.voice:
        return muted ? CupertinoIcons.speaker_slash : CupertinoIcons.speaker_2;
      case AutomationHeaderActionType.mic:
        return CupertinoIcons.mic;
      case AutomationHeaderActionType.devTools:
        return CupertinoIcons.chevron_left_slash_chevron_right;
      case AutomationHeaderActionType.assistant:
        return CupertinoIcons.sparkles;
      case AutomationHeaderActionType.history:
        return CupertinoIcons.clock;
    }
  }

  /// Asigna una celda táctil compacta sin caja decorativa cuando está inactivo.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isActive = active == true;
    final isAssistant = actionType == AutomationHeaderActionType.assistant;
    final assistantGold =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
    final color = isAssistant
        ? assistantGold
        : (isActive ? scheme.primary : scheme.onSurface);
    final duration =
        MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.of(context).accessibleNavigation
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Semantics(
      button: true,
      label: label,
      enabled: onTap != null,
      toggled: active,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 17,
          highlightShape: BoxShape.circle,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isActive
                      ? scheme.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: onTap == null ? 0.38 : 1.0,
                  child: Icon(_iconData(), size: 16, color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
