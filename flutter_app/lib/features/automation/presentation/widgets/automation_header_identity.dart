// automation_header_identity.dart — Identidad ejecutiva de la cabecera de Automatización.
//
// QUÉ HACE:
// Presenta la marca Nano AI ('AI' en azul) con el rostro del búho al lado (izquierdo o derecho)
// cuando está activo el modo Drawer cerrado, y el selector de nivel de autonomía debajo.
//
// CÓMO FUNCIONA:
// - Muestra el búho únicamente al lado de 'Nano AI' cuando `isDrawerMode && !isDrawerOpen`,
//   evitando que aparezca por encima del título o que se duplique con el Drawer abierto o el FAB inferior.
// - Permite abrir el Drawer al pulsar el búho, arrastrarlo a la izquierda/derecha para cambiar de lado,
//   o arrastrarlo hacia el FAB inferior para convertirlo en barra de navegación.
//
// POR QUÉ:
// Diseño iOS/Material Expressive limpio, sin solapamiento superior ni iconos repetidos (< 180 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_drawer_drop_button.dart';
import '../../../../core/widgets/navigation/nano_nav_mode_provider.dart';
import '../../domain/automation_policy.dart';
import '../automation_visual_theme.dart';

class AutomationHeaderIdentity extends ConsumerWidget {
  const AutomationHeaderIdentity({
    super.key,
    required this.mode,
    required this.onModeTap,
    required this.running,
  });

  final AgentAutomationMode mode;
  final VoidCallback onModeTap;
  final bool running;

  /// Sitúa el búho al lado de Nano AI solo en modo Drawer con el panel cerrado.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = AutomationVisual.of(context);
    final navState = ref.watch(nanoNavModeProvider);
    final showInlineOwl = navState.isDrawerMode && !navState.isDrawerOpen;
    final owlOnRight = navState.drawerOnRight;
    final notifier = ref.read(nanoNavModeProvider.notifier);

    final statusColor = running
        ? const Color(0xFF10B981)
        : (mode == AgentAutomationMode.autonomous
              ? const Color(0xFF6366F1)
              : visual.textMuted);

    final owlButton = NanoDrawerDropButton(
      onOpen: notifier.toggleDrawerMenu,
      onRestoreBar: notifier.convertToBottomBar,
      onSideChange: (right) => notifier.setDrawerSide(onRight: right),
    );

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    color: visual.text,
                    letterSpacing: -0.45,
                  ),
                  children: const [
                    TextSpan(text: 'Nano '),
                    TextSpan(
                      text: 'AI',
                      style: TextStyle(color: Color(0xFF3B82F6)),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (showInlineOwl && owlOnRight) ...[
              const SizedBox(width: 10),
              owlButton,
            ],
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          button: true,
          label: 'Nivel de autonomía: ${mode.label}. Cambiar nivel',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onModeTap,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: visual.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: visual.cardBorder.withValues(alpha: 0.70),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusColor,
                        boxShadow: running
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.60),
                                  blurRadius: 4,
                                  spreadRadius: 0.5,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 5.5),
                    Flexible(
                      child: Text(
                        mode.label,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                          color: visual.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3.5),
                    Icon(
                      CupertinoIcons.chevron_down,
                      size: 11,
                      color: visual.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Row(
      children: [
        if (showInlineOwl && !owlOnRight) ...[
          owlButton,
          const SizedBox(width: 10),
        ],
        Expanded(child: identity),
      ],
    );
  }
}
