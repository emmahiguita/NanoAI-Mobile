import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'browser_zoom_layout_toggle.dart';

/// QUÉ HACE:
/// Componente de selección rápida de escalas de zoom y reducción completa.
///
/// CÓMO FUNCIONA:
/// Muestra botones de porcentaje táctiles M3 Expressive
/// (5%, 10%, 20%, 30%, 50%, 75%, 100%, 150%, 200%, 300%, 400%, 500%) y botón de ajuste total.
///
/// POR QUÉ:
/// Permite reducción extrema libre por debajo de 30% y ajuste rápido (< 135 líneas).
class BrowserZoomQuickScales extends StatelessWidget {
  final double currentZoom;
  final bool isGridView;
  final ValueChanged<double> onSelectScale;
  final ValueChanged<bool>? onGridViewChanged;
  final VoidCallback onFitToScreen;
  final VoidCallback onMobileAdapt;

  const BrowserZoomQuickScales({
    super.key,
    required this.currentZoom,
    this.isGridView = false,
    required this.onSelectScale,
    this.onGridViewChanged,
    required this.onFitToScreen,
    required this.onMobileAdapt,
  });

  static const List<double> supportedScales = [
    0.05, // 5% Reducción extrema
    0.10, // 10% Reducción total
    0.20, // 20% Panorama libre
    0.30, // 30% Reducido
    0.50, // 50% Mitad
    0.75, // 75% Compacto
    1.00, // 100% Normal
    1.50, // 150% Grande
    2.00, // 200% Detalle
    3.00,
    4.00,
    5.00,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onGridViewChanged != null)
          BrowserZoomLayoutToggle(
            isGridView: isGridView,
            onChanged: onGridViewChanged!,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            'Escalas rápidas de reducción y ampliación',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            const cols = 4;
            const gap = 6.0;
            final chipWidth =
                (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: supportedScales.map((scale) {
                final percent = (scale * 100).round();
                final isSelected = (currentZoom - scale).abs() < 0.03;
                final isUltraZoomOut = scale <= 0.30;

                return SizedBox(
                  width: chipWidth,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelectScale(scale);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? scheme.primary
                            : (isUltraZoomOut
                                  ? scheme.primary.withValues(alpha: 0.12)
                                  : scheme.surfaceContainerHighest.withValues(
                                      alpha: 0.55,
                                    )),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '$percent%',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w600,
                          color: isSelected
                              ? scheme.onPrimary
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 12),
        // Acciones adaptativas Material 3 Expressive: ajuste panorámico y modo móvil real.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                onFitToScreen();
              },
              icon: const Icon(Icons.fullscreen_exit_rounded, size: 18),
              label: const Text(
                'Ajustar pantalla',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                shape: const StadiumBorder(),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                onMobileAdapt();
              },
              icon: const Icon(Icons.smartphone_rounded, size: 18),
              label: const Text(
                'Adaptar a móvil',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                shape: const StadiumBorder(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
