// database_zoom_controller.dart
//
// QUÉ HACE:
// Administra el estado de escala (zoom) y el botón selector rápido de la barra
// superior del Estudio de Base de Datos en Terminal.
//
// CÓMO FUNCIONA:
// - Expone un ValueNotifier<double> acotado entre 25% (0.25) y 300% (3.0).
// - Provee un botón compacto en la AppBar con menú de escalas predefinidas
//   para usar con un toque además del pellizco con dos dedos.

library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Rango y controlador de escala para la vista de Base de Datos.
class DatabaseZoomController extends ValueNotifier<double> {
  DatabaseZoomController([super._value = normal]);

  static const double min = 0.25;
  static const double max = 3.0;
  static const double normal = 1.0;
  static const List<double> presets = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];

  /// Normaliza y publica una nueva escala solo cuando el cambio es perceptible.
  void setZoom(double next) {
    final safe = next.isFinite ? next.clamp(min, max) : normal;
    final target = (safe * 100).round() / 100.0;
    if ((target - value).abs() >= 0.005) value = target;
  }

  void step(double delta) => setZoom(value + delta);
  void reset() => setZoom(normal);
}

/// Botón compacto de la barra superior para ajustar o restablecer el zoom.
class DatabaseZoomButton extends StatelessWidget {
  final DatabaseZoomController controller;
  final NanoColors colors;

  const DatabaseZoomButton({
    super.key,
    required this.controller,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: controller,
      builder: (context, zoom, _) => PopupMenuButton<double>(
        tooltip: 'Zoom de datos (${(zoom * 100).round()}%)',
        onSelected: controller.setZoom,
        itemBuilder: (_) => [
          for (final scale in DatabaseZoomController.presets)
            PopupMenuItem<double>(
              value: scale,
              child: Text('${(scale * 100).round()}%'),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.zoom_in_rounded, size: 15, color: colors.primary),
                  const SizedBox(width: 4),
                  Text(
                    '${(zoom * 100).round()}%',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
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
