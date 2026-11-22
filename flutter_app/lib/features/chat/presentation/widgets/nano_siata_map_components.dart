// nano_siata_map_components.dart — Controles HUD adaptativos del visor cartográfico.
// QUÉ HACE: Renderiza la barra de capas meteorológicas y el HUD de zoom/GPS usando tokens del tema.
// POR QUÉ: Reutiliza controles entre el visor modal y la ventana PiP bajo 150 líneas.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

import 'nano_siata_map_controller.dart';

export 'nano_siata_map_controller.dart';

/// Barra horizontal adaptativa para seleccionar capas meteorológicas en vivo.
class NanoSiataLayerBar extends StatelessWidget {
  const NanoSiataLayerBar({
    super.key,
    required this.selectedLayer,
    required this.onSelect,
    required this.isDark,
  });

  final SiataLayer selectedLayer;
  final ValueChanged<SiataLayer> onSelect;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeBg = scheme.primary.withValues(alpha: isDark ? 0.22 : 0.12);
    final inactiveBg = scheme.onSurface.withValues(alpha: 0.05);
    final activeBorder = scheme.primary.withValues(alpha: 0.45);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: SiataLayer.values.map((layer) {
          final active = selectedLayer == layer;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              onTap: () => onSelect(layer),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
                curve: NanoMotionCurves.emphasized,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? activeBg : inactiveBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? activeBorder : Colors.transparent,
                    width: 0.9,
                  ),
                ),
                child: Text(
                  layer.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// HUD compacto y adaptativo de controles de zoom y GPS para el mapa interactivo.
class NanoSiataZoomHud extends StatelessWidget {
  const NanoSiataZoomHud({
    super.key,
    required this.isDark,
    required this.locationShared,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onLocate,
  });

  final bool isDark;
  final bool locationShared;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = scheme.outlineVariant.withValues(alpha: 0.45);
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _hudBtn(Icons.add_rounded, 'Acercar', onZoomIn, color: scheme.onSurface),
          Container(width: 1, height: 14, color: dividerColor),
          _hudBtn(Icons.remove_rounded, 'Alejar', onZoomOut, color: scheme.onSurface),
          Container(width: 1, height: 14, color: dividerColor),
          _hudBtn(
            locationShared
                ? Icons.my_location_rounded
                : Icons.location_searching_rounded,
            'Mi ubicación',
            onLocate,
            color: locationShared ? scheme.primary : scheme.onSurface,
          ),
        ],
      ),
    );
  }

  Widget _hudBtn(IconData icon, String label, VoidCallback onTap, {Color? color}) =>
      Semantics(
        label: label,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      );
}
