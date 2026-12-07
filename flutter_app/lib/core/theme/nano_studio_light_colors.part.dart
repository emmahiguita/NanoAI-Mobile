part of 'design_tokens.dart';

// nano_studio_light_colors.part.dart — Paletas claras profesionales Studio de Nano AI.
//
// QUÉ HACE:
// Define 3 temas claros editoriales de alta legibilidad:
// [NanoNordicLightColors] (Nórdico Nieve), [NanoLavenderLightColors] (Lavanda y Niebla) y
// [NanoTurquoiseLightColors] (Turquesa y Arena).
//
// CÓMO FUNCIONA:
// Extiende [_TintedLightColors] para heredar superficies claras, tintes de vidrio y
// semántica sin duplicar getters base.
//
// POR QUÉ EXISTE:
// Equilibra el catálogo de temas claros con paletas sobrias WCAG AA+/AAA (< 200 líneas, SRP).

/// Nórdico Nieve: lienzo ártico limpio con azul acero escandinavo (7.2:1 AAA).
class NanoNordicLightColors extends _TintedLightColors {
  const NanoNordicLightColors();

  @override
  Color get primary => const Color(0xFF2B5B84);
  @override
  Color get primaryContainer => const Color(0xFFDBEAF7);
  @override
  Color get onPrimaryContainer => const Color(0xFF163552);
  @override
  Color get secondary => const Color(0xFF3E7CB1);
  @override
  Color get secondaryContainer => const Color(0xFFEDF4FA);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFEAF0F6);
  @override
  Color get background => const Color(0xFFF4F7FA);
  @override
  Color get onSurface => const Color(0xFF101C28);
  @override
  Color get onSurfaceVariant => const Color(0xFF475A6E);
  @override
  Color get outline => const Color(0xFFC5D4E3);
  @override
  Color get outlineVariant => const Color(0xFFDCE6F0);
}

/// Lavanda y Niebla: porcelana fría suave con lavanda pizarra ejecutiva (7.3:1 AAA).
class NanoLavenderLightColors extends _TintedLightColors {
  const NanoLavenderLightColors();

  @override
  Color get primary => const Color(0xFF5B4B9E);
  @override
  Color get primaryContainer => const Color(0xFFE9E4FA);
  @override
  Color get onPrimaryContainer => const Color(0xFF342869);
  @override
  Color get secondary => const Color(0xFF7B6BC4);
  @override
  Color get secondaryContainer => const Color(0xFFF3F0FC);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFEFECF8);
  @override
  Color get background => const Color(0xFFF7F5FC);
  @override
  Color get onSurface => const Color(0xFF171329);
  @override
  Color get onSurfaceVariant => const Color(0xFF524C6E);
  @override
  Color get outline => const Color(0xFFD1CBE8);
  @override
  Color get outlineVariant => const Color(0xFFE6E1F5);
}

/// Turquesa y Arena: blanco costero luminoso con turquesa oceánico profundo (5.4:1 AA+).
class NanoTurquoiseLightColors extends _TintedLightColors {
  const NanoTurquoiseLightColors();

  @override
  Color get primary => const Color(0xFF0F766E);
  @override
  Color get primaryContainer => const Color(0xFFCCFBF1);
  @override
  Color get onPrimaryContainer => const Color(0xFF114D49);
  @override
  Color get secondary => const Color(0xFF14B8A6);
  @override
  Color get secondaryContainer => const Color(0xFFEAFBF8);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFE9F3F1);
  @override
  Color get background => const Color(0xFFF6FAF9);
  @override
  Color get onSurface => const Color(0xFF0D211F);
  @override
  Color get onSurfaceVariant => const Color(0xFF42635F);
  @override
  Color get outline => const Color(0xFFC2DBD7);
  @override
  Color get outlineVariant => const Color(0xFFDBEBE8);
}
