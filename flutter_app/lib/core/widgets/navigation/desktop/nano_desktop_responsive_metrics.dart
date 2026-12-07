// QUÉ HACE: Calcula mínimos de panel coherentes con el zoom del escritorio.
// CÓMO FUNCIONA: Lee el textScaler que NanoDesktopScaleWrapper ya propaga.
// POR QUÉ: Permite tres paneles a zoom reducido y conserva legibilidad al ampliarlo.

import 'package:flutter/material.dart';

/// Ancho mínimo lógico de una herramienta en el mosaico desktop.
double nanoDesktopPaneMinWidth(BuildContext context) {
  final scale = MediaQuery.textScalerOf(
    context,
  ).scale(1.0).clamp(0.70, 1.35).toDouble();
  return (240.0 * scale).clamp(180.0, 300.0);
}

/// Alto mínimo lógico de una herramienta en el mosaico desktop.
double nanoDesktopPaneMinHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(
    context,
  ).scale(1.0).clamp(0.70, 1.35).toDouble();
  return (210.0 * scale).clamp(160.0, 270.0);
}
