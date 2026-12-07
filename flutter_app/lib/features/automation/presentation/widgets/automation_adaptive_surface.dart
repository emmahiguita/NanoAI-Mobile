// automation_adaptive_surface.dart — Contenedor de superficie sutil para paneles en tablet y escritorio.
// QUÉ HACE: Envuelve bloques de listas (Agentes, Herramientas) en una tarjeta traslúcida con borde hairline.
// CÓMO FUNCIONA: Aplica radio 18, relleno sutil dependiente del tema oscuro/claro y encabezado tipográfico.
// POR QUÉ EXISTE: Aísla la presentación de paneles anchos por SRP manteniendo cada archivo < 200 líneas.
library;

import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

/// Superficie contenedora ligera usada en vistas de dos columnas (`>= 600dp`).
class AutomationAdaptiveSurface extends StatelessWidget {
  const AutomationAdaptiveSurface({
    super.key,
    required this.visual,
    required this.child,
  });

  final AutomationVisualPalette visual;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: visual.isDark
            ? Colors.white.withValues(alpha: 0.028)
            : Colors.black.withValues(alpha: 0.022),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: visual.cardBorder.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: child,
      ),
    );
  }
}
