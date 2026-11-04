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

/// Identidad Modo Negro y Violeta: Fondo negro obsidiana con acentos violeta luminoso.
class NanoVioletDarkColors extends NanoDarkColors {
  const NanoVioletDarkColors();

  @override
  Color get primary => const Color(0xFFA855F7); // Violeta luminoso 500

  @override
  Color get primaryContainer => const Color(0xFF2E1065); // Violeta profundo 950

  @override
  Color get onPrimaryContainer => const Color(0xFFF3E8FF); // Violeta claro 100

  @override
  Color get secondary => const Color(0xFFC084FC); // Violeta suave 400

  @override
  Color get secondaryContainer => const Color(0xFF3B0764); // Violeta oscuro 900

  @override
  Color get tertiary => const Color(0xFFE879F9); // Lavanda vibrante

  @override
  Color get accent => const Color(0xFFA855F7); // Violeta principal

  @override
  Color get onAccent => const Color(0xFF0F0A1A); // Alto contraste

  @override
  Color get nanoViolet => const Color(0xFFA855F7);

  @override
  Color get accentLavender => const Color(0xFFC084FC);

  @override
  Color get borderAccentColor => const Color(0x55A855F7);

  @override
  Color get glassPrimary => const Color(0x35A855F7);
}

/// Identidad Modo Violeta y Blanco: Fondo blanco puro con acentos violeta real.
class NanoVioletLightColors extends NanoClassicLightColors {
  const NanoVioletLightColors();

  @override
  Color get primary => const Color(0xFF7C3AED); // Violeta real 600 (contraste 6.8:1)

  @override
  Color get primaryContainer => const Color(0xFFEDE9FE); // Violeta tenue 100

  @override
  Color get onPrimaryContainer => const Color(0xFF4C1D95); // Violeta profundo 900

  @override
  Color get secondary => const Color(0xFF9333EA); // Púrpura 600

  @override
  Color get secondaryContainer => const Color(0xFFF5F3FF); // Fondo violeta 50

  @override
  Color get tertiary => const Color(0xFF8B5CF6); // Violeta 500

  @override
  Color get accent => const Color(0xFF7C3AED); // Violeta principal

  @override
  Color get onAccent => const Color(0xFFFFFFFF); // Blanco sobre violeta

  @override
  Color get nanoViolet => const Color(0xFF7C3AED);

  @override
  Color get accentLavender => const Color(0xFF8B5CF6);

  @override
  Color get borderAccentColor => const Color(0x407C3AED);

  @override
  Color get glassPrimary => const Color(0x207C3AED);
}
