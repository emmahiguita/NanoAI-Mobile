// automation_header_identity.dart — Identidad ejecutiva de la cabecera de Automatización.
//
// QUÉ HACE:
// Presenta la marca Nano AI ('AI' en azul) con tipografía limpia y el selector interactivo
// de nivel de autonomía (Autónomo, Asistido, Manual) con micro-indicador LED de estado.
//
// CÓMO FUNCIONA:
// - Despliega el título 'Nano AI' sin duplicar el botón de búho del Drawer, el cual ya es
//   administrado exclusivamente por el contenedor superior NanoDrawerHeader.
// - Ofrece acceso táctil para seleccionar el nivel de autonomía y muestra el indicador LED.
//
// POR QUÉ:
// Elimina la duplicación del icono del búho en la parte superior y mantiene el código < 130 líneas.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../domain/automation_policy.dart';
import '../automation_visual_theme.dart';

class AutomationHeaderIdentity extends StatelessWidget {
  const AutomationHeaderIdentity({
    super.key,
    required this.mode,
    required this.onModeTap,
    required this.running,
  });

  final AgentAutomationMode mode;
  final VoidCallback onModeTap;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);

    final statusColor = running
        ? const Color(0xFF10B981)
        : (mode == AgentAutomationMode.autonomous
              ? const Color(0xFF6366F1)
              : visual.textMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
  }
}
