// browser_view_mode_button.dart — Alternador 1-toque entre Página activa y Carrusel de pestañas.
// QUÉ HACE: Muestra el contador de pestañas abiertas y alterna directamente entre la página
//   activa y el carrusel 3D con un solo toque (estilo Safari/Chrome).
// CÓMO FUNCIONA: Botón compacto sin menú intermedio que invoca `onSelected` con el modo opuesto.
// POR QUÉ EXISTE: Elimina fricción de menús con vistas redundantes (< 60 líneas SRP).
library;

import 'package:flutter/material.dart';
import 'browser_display_mode.dart';

class BrowserViewModeButton extends StatelessWidget {
  const BrowserViewModeButton({
    super.key,
    required this.mode,
    required this.tabCount,
    required this.onSelected,
  });

  final BrowserDisplayMode mode;
  final int tabCount;
  final ValueChanged<BrowserDisplayMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inCarousel = mode == BrowserDisplayMode.carousel3D;
    return IconButton(
      tooltip: inCarousel ? 'Volver a la página activa' : 'Pestañas ($tabCount)',
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 40),
      onPressed: () => onSelected(
        inCarousel ? BrowserDisplayMode.focused : BrowserDisplayMode.carousel3D,
      ),
      icon: Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: inCarousel
              ? scheme.primary.withValues(alpha: 0.18)
              : scheme.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(5.5),
          border: Border.all(
            color: inCarousel
                ? scheme.primary
                : scheme.onSurface.withValues(alpha: 0.48),
            width: 1.3,
          ),
        ),
        child: Text(
          '$tabCount',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: inCarousel ? scheme.primary : scheme.onSurface,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}
