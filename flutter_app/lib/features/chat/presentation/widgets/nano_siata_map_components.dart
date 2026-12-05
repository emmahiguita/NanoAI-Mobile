// nano_siata_map_components.dart — Controles HUD adaptativos del visor cartográfico único.
// QUÉ HACE: Renderiza los botones de zoom (+/-) y centrado GPS usando tokens reales del tema.
// CÓMO FUNCIONA: Expone acciones semánticas accesibles reutilizables entre modal y ventana PiP.
// POR QUÉ EXISTE: Evita duplicar controles de mapa y mantiene archivos modulares < 200 líneas.
library;

import 'package:flutter/material.dart';

export 'nano_siata_map_controller.dart';

/// Cápsula vertical compacta de controles de zoom y GPS para evitar colisión con el HUD inferior.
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
        boxShadow: const [BoxShadow(color: Color(0x28000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _hudBtn(Icons.add_rounded, 'Acercar', onZoomIn, color: scheme.onSurface),
          Container(width: 18, height: 1, color: dividerColor),
          _hudBtn(Icons.remove_rounded, 'Alejar', onZoomOut, color: scheme.onSurface),
          Container(width: 18, height: 1, color: dividerColor),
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
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      );
}
