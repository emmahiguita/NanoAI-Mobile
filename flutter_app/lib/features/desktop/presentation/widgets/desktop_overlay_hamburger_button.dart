// desktop_overlay_hamburger_button.dart — Botón circular de menú del escritorio VNC.
//
// QUÉ HACE: Renderiza el disparador circular flotante que abre la hoja de
//   opciones del escritorio Linux, adaptando su tamaño en modo horizontal.
// CÓMO FUNCIONA: Usa [Material] + [InkWell] circular con halo translúcido,
//   respeta [NanoThemeExtension.glassEnabled] para evitar blur innecesario y
//   verifica [Overlay.maybeOf] antes de envolver en [Tooltip].
// POR QUÉ EXISTE: Elimina el riesgo de error visual "No Overlay" y aplica
//   respuesta táctil Material 3 Expressive consistente con el resto del overlay.

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Botón circular flotante con halo translúcido para abrir el menú del
/// escritorio remoto (respeta `compact` en modo horizontal).
class DesktopOverlayHamburgerButton extends StatelessWidget {
  final Color accent;
  final bool compact;
  final VoidCallback onTap;

  const DesktopOverlayHamburgerButton({
    super.key,
    required this.accent,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ext = NanoThemeExtension.of(context);
    final outerSize = compact ? 38.0 : 44.0;
    final innerSize = compact ? 30.0 : 34.0;
    final iconSize = compact ? 17.0 : 19.0;

    final innerCircle = Container(
      width: innerSize,
      height: innerSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xDE0E1424),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.8,
        ),
      ),
      child: Icon(Icons.menu_rounded, color: Colors.white, size: iconSize),
    );

    final core = ClipOval(
      child: ext.glassEnabled && ext.glassBlur > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: innerCircle,
            )
          : innerCircle,
    );

    final button = Semantics(
      label: 'Más opciones',
      button: true,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          splashColor: accent.withValues(alpha: 0.24),
          child: Container(
            width: outerSize,
            height: outerSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x66080C16),
              border: Border.all(
                color: accent.withValues(alpha: 0.28),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.18),
                  blurRadius: 14,
                  spreadRadius: 1,
                ),
                const BoxShadow(color: Colors.black54, blurRadius: 10),
              ],
            ),
            child: Center(child: core),
          ),
        ),
      ),
    );

    // Protege contra el error visual "No Overlay" si no existe ancestro Overlay.
    if (Overlay.maybeOf(context) == null) return button;
    return Tooltip(message: 'Más opciones', child: button);
  }
}
