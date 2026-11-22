// nano_border_beam_theme.dart — Paletas y presets para el efecto Border Beam de Libraries.dev.
// QUÉ HACE: Define variantes de color (colorful, ocean, sunset, mono), modos de animación (rotate, pulse) y física del haz.
// CÓMO FUNCIONA: Estructura inmutable desacoplada de la renderización en Canvas.
// POR QUÉ: Permite reutilizar el efecto Border Beam en tarjetas de modelos, ventanas flotantes y botones (< 100 líneas).
library;

import 'package:flutter/material.dart';

/// Modo de animación del haz lumínico perimetral.
enum NanoBorderBeamMode {
  /// Haz viajero perimetral con rotación continua en el borde exterior.
  rotate,

  /// Haz pulsante de respiración suave (pulse-inner).
  pulse,
}

/// Paleta cromática de alta fidelidad para el haz perimetral.
class NanoBorderBeamPalette {
  final String name;
  final List<Color> colors;
  final Color glowColor;

  const NanoBorderBeamPalette({
    required this.name,
    required this.colors,
    required this.glowColor,
  });

  /// Borde neutro monocromo (sin colores fluorescentes ni arcoíris).
  static const colorful = mono;

  /// Gradiente neutro slate/plata.
  static const ocean = mono;

  /// Gradiente neutro cálido-plata.
  static const sunset = mono;

  /// Metálico monocromo / Titanio.
  static const mono = NanoBorderBeamPalette(
    name: 'mono',
    colors: [
      Color(0xFFE2E8F0),
      Color(0xFF94A3B8),
      Color(0xFF475569),
      Color(0xFF94A3B8),
      Color(0xFFE2E8F0),
    ],
    glowColor: Color(0x22CBD5E1),
  );
}
