import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/browser_zoom_range.dart';

/// QUÉ HACE:
/// Selector dual Material 3 Expressive que alterna en tiempo real entre
/// "Vista columna" (miniatura centrada clásica) y "Vista en cuadro" (mosaico
/// adaptativo que ocupa el 100% del ancho y las esquinas).
///
/// CÓMO FUNCIONA:
/// Renderiza dos tarjetas táctiles accesibles con transición suave respetando
/// `MediaQuery.disableAnimationsOf` y emite el booleano `isGridView` al tocar.
///
/// POR QUÉ EXISTE:
/// Separa la selección de modo de distribución visual respecto de los chips de
/// porcentaje en `BrowserZoomQuickScales` (SRP, < 110 líneas).
class BrowserZoomLayoutToggle extends StatelessWidget {
  final bool isGridView;
  final ValueChanged<bool> onChanged;

  const BrowserZoomLayoutToggle({
    super.key,
    required this.isGridView,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dur = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    Widget buildOption({
      required bool grid,
      required IconData icon,
      required String title,
      required String subtitle,
    }) {
      final selected = isGridView == grid;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (selected) return;
            HapticFeedback.selectionClick();
            onChanged(grid);
          },
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? scheme.primary
                    : scheme.outlineVariant.withValues(alpha: 0.35),
                width: selected ? 1.3 : 0.8,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? scheme.onPrimaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: selected
                              ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          buildOption(
            grid: false,
            icon: Icons.view_agenda_outlined,
            title: 'Columna',
            subtitle: 'Miniatura centrada',
          ),
          const SizedBox(width: 8),
          buildOption(
            grid: true,
            icon: Icons.grid_view_rounded,
            title: 'En cuadro',
            subtitle: 'Ocupa todo el espacio',
          ),
        ],
      ),
    );
  }
}

/// Barra superior de paso fino (`- | porcentaje / Toca para 100% | +`) del panel de zoom.
class BrowserZoomStepRow extends StatelessWidget {
  final double zoom;
  final ValueChanged<double> onApplyZoom;

  const BrowserZoomStepRow({
    super.key,
    required this.zoom,
    required this.onApplyZoom,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canReset = (zoom - 1.0).abs() > 0.01;
    return Row(
      children: [
        Semantics(
          label: 'Reducir zoom',
          button: true,
          child: IconButton(
            onPressed: zoom > BrowserZoomRange.minimum
                ? () => onApplyZoom(zoom - (zoom <= 0.15 ? 0.02 : 0.05))
                : null,
            icon: const Icon(Icons.remove_rounded),
          ),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: canReset ? () => onApplyZoom(1.0) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(zoom * 100).round()}%',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (canReset)
                    Text(
                      'Toca para 100%',
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
                    ),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          label: 'Ampliar zoom',
          button: true,
          child: IconButton(
            onPressed: zoom < BrowserZoomRange.maximum
                ? () => onApplyZoom(zoom + 0.05)
                : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ),
      ],
    );
  }
}
