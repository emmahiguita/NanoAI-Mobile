// desktop_overlay_pill_button.dart — Botón circular y divisor de la barra superior VNC.
//
// QUÉ HACE: Provee [DesktopOverlayPillButton] y [DesktopOverlayPillDivider]
//   para las acciones rápidas de la píldora superior del escritorio remoto.
// CÓMO FUNCIONA: Envuelve el botón en [Material] + [InkWell] con semántica
//   accesible y valida [Overlay.maybeOf] antes de instanciar [Tooltip].
// POR QUÉ EXISTE: Corrige el error visual "No Overlay" (cajas rojas con texto
//   amarillo) si el componente se monta fuera de un ancestro [Overlay].

import 'package:flutter/material.dart';

/// Divisor vertical translúcido entre grupos de acciones de la píldora.
class DesktopOverlayPillDivider extends StatelessWidget {
  final double height;
  const DesktopOverlayPillDivider({super.key, this.height = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      color: Colors.white.withValues(alpha: 0.16),
    );
  }
}

/// Botón circular de acción dentro de la píldora flotante del escritorio remoto.
class DesktopOverlayPillButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final Color activeColor;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  const DesktopOverlayPillButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.selected = false,
    required this.activeColor,
    this.size = 34,
    this.iconSize = 19,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      label: tooltip,
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          splashColor: activeColor.withValues(alpha: 0.24),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: selected
                ? BoxDecoration(
                    color: activeColor.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: activeColor.withValues(alpha: 0.6),
                      width: 0.8,
                    ),
                  )
                : null,
            child: Icon(
              icon,
              size: iconSize,
              color: selected
                  ? activeColor
                  : Colors.white.withValues(alpha: 0.88),
            ),
          ),
        ),
      ),
    );

    // Protege contra el error "No Overlay widget found" cuando no existe Overlay.
    if (Overlay.maybeOf(context) == null) return button;
    return Tooltip(message: tooltip, child: button);
  }
}
