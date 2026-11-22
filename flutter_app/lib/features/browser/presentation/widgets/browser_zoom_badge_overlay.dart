import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Indicador flotante temporal con el porcentaje de zoom activo de la página web.
/// 
/// - ¿Qué hace?: Muestra una pastilla oscura elegante con el porcentaje de escala actual (ej. 125%).
/// - ¿Cómo funciona?: Se desvanece suavemente mediante `AnimatedOpacity` e `IgnorePointer`.
/// - ¿Por qué?: Proporciona feedback visual instantáneo sin interferir con la interacción web (UX).
class BrowserZoomBadgeOverlay extends StatelessWidget {
  final bool visible;
  final double scale;
  final Color accentColor;

  const BrowserZoomBadgeOverlay({
    super.key,
    required this.visible,
    required this.scale,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dur = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    // Mantiene el nodo en árbol para que AnimatedOpacity y AnimatedScale
    // ejecuten su transición real de entrada/salida (antes se desmontaba de golpe).
    return Positioned(
      top: 12,
      right: 12,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: dur,
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: visible ? 1.0 : 0.90,
            duration: dur,
            curve: Curves.easeOutCubic,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.40),
                  width: 0.9,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.zoom_in, size: 14, color: accentColor),
                  const SizedBox(width: 5),
                  Text(
                    '${(scale * 100).round()}%',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
