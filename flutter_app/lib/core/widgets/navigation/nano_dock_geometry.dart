import 'package:flutter/material.dart';

/// Calcula el ancho responsivo de la cápsula de navegación inferior Liquid Glass.
///
/// 1. Qué hace: Proporciona un ancho ergonómico proporcional a la pantalla para el dock flotante.
/// 2. Para qué sirve: Evita que los 3 destinos y el botón FAB se compriman o distorsionen.
/// 3. Cómo funciona: Deduce los márgenes laterales del ancho de pantalla y limita a una franja segura.
/// 4. Entradas y salidas: Recibe [BuildContext] y devuelve un valor double entre 310 y 396 dp.
/// 5. Dependencias: `MediaQuery.sizeOf(context)`.
/// 6. Estado modificado: Ninguno (función pura).
/// 7. Errores controlados: Protege contra anchos infinitos o pantallas extremadamente estrechas.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (geometría de navegación).
double nanoNavigationWidth(BuildContext context) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  if (!screenWidth.isFinite || screenWidth <= 0) return 330.0;
  // Margen ergonómico lateral de 18dp a cada lado, permitiendo espacio natural para cada destino
  return (screenWidth - 36.0).clamp(310.0, 396.0);
}
