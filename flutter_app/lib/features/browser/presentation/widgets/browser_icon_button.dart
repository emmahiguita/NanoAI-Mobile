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

  const BrowserIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;

    return Semantics(
      button: true,
      label: label,
      enabled: enabled,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: enabled
                ? () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  }
                : null,
            child: Center(
              child: Icon(
                icon,
                size: 18,
                color: enabled
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant.withValues(alpha: 0.42),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
