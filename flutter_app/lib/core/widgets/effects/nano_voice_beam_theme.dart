// nano_voice_beam_theme.dart — Paletas y configuración para el efecto VoiceBeam.
// QUÉ HACE: Define las paletas cromáticas, modos de geometría y envolvente física de audio.
// CÓMO FUNCIONA: Estructura inmutable con gradientes inspirados en iOS / Libraries.dev (Cyber, Sunset, Emerald).
// POR QUÉ: Permite desacoplar el renderizado del CustomPainter de los valores de diseño y temas (< 200 líneas).
library;

import 'package:flutter/material.dart';

/// Preset geométrico del efecto VoiceBeam.
enum NanoVoiceBeamType {
  /// Borde inferior para campos de texto / barras de chat (~350px).
  input,

  /// Cápsula compacta para grabación flotante o notas de voz (~160x44px).
  pill,

  /// Borde inferior de la pantalla completa (estilo Siri / Google Gemini Live).
  screenEdge,
}

/// Paleta de colores para el halo de voz y el haz de pensamiento.
class NanoVoiceBeamPalette {
  const NanoVoiceBeamPalette({
    required this.name,
    required this.colors,
    required this.glowColor,
    required this.beamColor,
  });

  final String name;
  final List<Color> colors;
  final Color glowColor;
  final Color beamColor;

  /// Paleta neutra sobria (sin bordes fluorescentes en barras ni campos de texto).
  static const cyber = NanoVoiceBeamPalette(
    name: 'cyber',
    colors: [
      Color(0xFFE2E8F0),
      Color(0xFFCBD5E1),
      Color(0xFF94A3B8),
      Color(0xFFCBD5E1),
      Color(0xFFE2E8F0),
    ],
    glowColor: Color(0x1ACBD5E1),
    beamColor: Color(0xFFE2E8F0),
  );

  static const sunset = cyber;

  static const emerald = cyber;
}

/// Configuración física de envolvente de audio para respuesta natural al habla.
class NanoVoiceBeamPhysics {
  const NanoVoiceBeamPhysics({
    this.gain = 1.4,
    this.noiseFloor = 0.04,
    this.maxBloomHeight = 32.0,
    this.beamThickness = 2.5,
  });

  /// Multiplicador de sensibilidad para detectar susurros o habla baja.
  final double gain;

  /// Umbral de ruido ambiente bajo el cual el halo permanece reposado.
  final double noiseFloor;

  /// Altura máxima del halo cuando el volumen RMS alcanza su punto máximo.
  final double maxBloomHeight;

  /// Grosor de la línea del haz de luz oscilante.
  final double beamThickness;
}
