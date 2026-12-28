import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// QUÉ HACE:
/// Botón de acción circular compacto estilo iOS para la barra de navegación web.
///
/// CÓMO FUNCIONA:
/// Usa un área táctil de 34x34 con icono centrado de 17px, bordes redondeados y feedback háptico.
///
/// POR QUÉ:
/// Entrega una respuesta táctil nativa y limpia sin recortes ni desbordamientos (< 50 líneas).
class BrowserIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isActive;

  const BrowserIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        enabled: enabled,
        child: SizedBox(
          width: 24,
          height: 32,
          child: Material(
            color: isActive
                ? scheme.primaryContainer.withValues(alpha: 0.72)
                : Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled
                  ? () {
                      HapticFeedback.lightImpact();
                      onPressed!();
                    }
                  : null,
              child: Center(
                child: Icon(
                  icon,
                  size: 14.5,
                  color: !enabled
                      ? scheme.onSurfaceVariant.withValues(alpha: 0.42)
                      : (isActive ? scheme.primary : scheme.onSurface),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
