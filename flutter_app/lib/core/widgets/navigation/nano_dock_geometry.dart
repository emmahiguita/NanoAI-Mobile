// nano_dock_geometry.dart — Cálculos geométricos responsivos y reserva inferior del dock.
// QUÉ HACE: Centraliza el ancho de la cápsula flotante y la holgura inferior de scroll.
// CÓMO FUNCIONA: Combina breakpoints de pantalla, orientación y `MediaQuery.paddingOf`.
// POR QUÉ EXISTE: Evita filas ocultas bajo el dock y duplicación de fórmulas en pantallas (DRY/SRP).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/nano_breakpoint.dart';
import 'nano_nav_constants.dart';

/// Calcula el ancho responsivo de la cápsula de navegación inferior Liquid Glass.
///
/// 1. Qué hace: Proporciona un ancho ergonómico proporcional al viewport para el dock flotante.
/// 2. Para qué sirve: Evita truncar el lanzador de órdenes en tablet/escritorio y previene overflow en móvil.
/// 3. Cómo funciona: Escala por tramos (`<600` móvil, `600..900` tablet, `>=900` escritorio) y amplía al escribir.
/// 4. Entradas y salidas: Recibe [screenWidth] y [searchExpanded]; devuelve ancho lógico seguro en dp.
/// 5. Dependencias: [NanoBreakpoints].
/// 6. Estado modificado: Ninguno (función pura).
/// 7. Errores controlados: Tolera anchos no finitos o <= 0 devolviendo 330 dp.
/// 8. Responsabilidad arquitectónica: Core/Presentation (geometría compartida del dock).
double nanoNavigationWidthFor(double screenWidth, {bool searchExpanded = false}) {
  if (!screenWidth.isFinite || screenWidth <= 0) return 330.0;
  if (screenWidth >= NanoBreakpoints.mediumMax) {
    final target = searchExpanded ? 680.0 : 560.0;
    return math.min(target, screenWidth - 64.0);
  }
  if (screenWidth >= NanoBreakpoints.compactMax) {
    final target = searchExpanded ? 560.0 : 480.0;
    return math.min(target, screenWidth - 48.0);
  }
  final minDockWidth = math.min(300.0, math.max(0.0, screenWidth - 28.0));
  return (screenWidth - 36.0).clamp(minDockWidth, 376.0);
}

/// Resuelve el ancho del dock directamente desde el [BuildContext] actual.
double nanoNavigationWidth(BuildContext context) =>
    nanoNavigationWidthFor(MediaQuery.sizeOf(context).width);

/// Calcula la reserva inferior de scroll para que ninguna fila quede bajo la cápsula flotante.
///
/// 1. Qué hace: Unifica el margen inferior de listas y `CustomScrollView` bajo el dock.
/// 2. Para qué sirve: Impide que el último elemento interactivo quede oculto por la barra
///    flotante Liquid Glass o por la barra de gestos del sistema operativo.
/// 3. Cómo funciona: Toma el máximo entre la constante base por orientación y
///    `MediaQuery.paddingOf(context).bottom + extra` (ya proyectado por `NanoDockViewport`),
///    evitando sumar insets dos veces.
/// 4. Entradas y salidas: Recibe [context] y [extra] (20 dp por defecto); devuelve reserva en dp.
/// 5. Dependencias: [kNanoBarScrollReserve], [kNanoBarScrollReserveLandscape].
/// 6. Estado modificado: Ninguno (función pura).
/// 7. Errores controlados: Garantiza un mínimo seguro incluso si el shell aún no midió el dock.
/// 8. Responsabilidad arquitectónica: Core/Presentation (invariante visual anti-solapamiento).
double nanoDockBottomReserve(BuildContext context, {double extra = 20.0}) {
  final isLandscape =
      MediaQuery.orientationOf(context) == Orientation.landscape;
  final baseReserve = isLandscape
      ? kNanoBarScrollReserveLandscape
      : kNanoBarScrollReserve;
  return math.max(baseReserve, MediaQuery.paddingOf(context).bottom + extra);
}
