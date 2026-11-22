part of 'design_tokens.dart';

// nano_violet_colors.part.dart — Paletas semánticas Violeta y Blanco / Negro y Violeta.
//
// QUÉ HACE:
// Define las dos variantes cromáticas con acentos violetas profesionales:
// 1. [NanoVioletDarkColors]: Fondo negro obsidiana (#000000) con acentos violeta luminoso (#A855F7).
// 2. [NanoVioletLightColors]: Superficie blanca limpia (#FFFFFF) con violeta real (#7C3AED).
//
// CÓMO FUNCIONA:
// Hereda respectivamente de [NanoDarkColors] y [NanoClassicLightColors], sobrescribiendo
// únicamente los acentos, contenedores y reflejos de marca con contraste WCAG AAA.
//
// POR QUÉ:
// Satisface la solicitud de temas universales violeta/blanco y negro/violeta sin duplicar código (< 80 líneas).

/// Identidad Modo Negro y Violeta: Fondo negro obsidiana con acento grafito-pizarra sobrio.
class NanoVioletDarkColors extends NanoDarkColors {
  const NanoVioletDarkColors();

  @override
  Color get primary => const Color(0xFFCBD5E1); // Pizarra clara sobria

  @override
  Color get primaryContainer => const Color(0xFF1E293B); // Pizarra oscura 800

  @override
  Color get onPrimaryContainer => const Color(0xFFF8FAFC); // Blanco nítido

  @override
  Color get secondary => const Color(0xFF94A3B8); // Pizarra media 400

  @override
  Color get secondaryContainer => const Color(0xFF0F172A); // Pizarra profunda 900

  @override
  Color get tertiary => const Color(0xFFCBD5E1);

  @override
  Color get accent => const Color(0xFFCBD5E1);

  @override
  Color get onAccent => const Color(0xFF0F172A);

  @override
  Color get nanoViolet => const Color(0xFF94A3B8);

  @override
  Color get accentLavender => const Color(0xFFCBD5E1);

  @override
  Color get borderAccentColor => const Color(0x3394A3B8);

  @override
  Color get glassPrimary => const Color(0x2694A3B8);
}

/// Identidad Modo Violeta y Blanco: Fondo blanco puro con acento grafito-pizarra ejecutivo (sin morado saturado).
class NanoVioletLightColors extends NanoClassicLightColors {
  const NanoVioletLightColors();

  @override
  Color get primary => const Color(0xFF334155); // Grafito pizarra 700 (sobrio y legible)

  @override
  Color get primaryContainer => const Color(0xFFF1F5F9); // Pizarra tenue 100

  @override
  Color get onPrimaryContainer => const Color(0xFF0F172A); // Pizarra 900

  @override
  Color get secondary => const Color(0xFF475569); // Pizarra 600

  @override
  Color get secondaryContainer => const Color(0xFFF8FAFC); // Fondo pizarra 50

  @override
  Color get tertiary => const Color(0xFF475569);

  @override
  Color get accent => const Color(0xFF334155);

  @override
  Color get onAccent => const Color(0xFFFFFFFF);

  @override
  Color get nanoViolet => const Color(0xFF475569);

  @override
  Color get accentLavender => const Color(0xFF64748B);

  @override
  Color get borderAccentColor => const Color(0x26334155);

  @override
  Color get glassPrimary => const Color(0x14334155);
}
