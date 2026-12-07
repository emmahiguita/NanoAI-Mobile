part of 'design_tokens.dart';

// nano_expressive_light_colors.part.dart — Paletas claras profesionales en rosa, rojo y cian.
// QUÉ HACE: Define [NanoRoseLightColors], [NanoCrimsonLightColors] y [NanoCyanLightColors].
// CÓMO FUNCIONA: Extiende [_TintedLightColors] heredando tokens vítreos sobre fondo luminoso.
// POR QUÉ EXISTE: Responde a temas Rosa y Blanco, Rojo y Blanco y Cian y Blanco con contraste AA+.

/// Rosa y Blanco: porcelana rosada luminosa con rosa fucsia ejecutivo (6.1:1 AA+).
class NanoRoseLightColors extends _TintedLightColors {
  const NanoRoseLightColors();

  @override
  Color get primary => const Color(0xFFBE185D);
  @override
  Color get primaryContainer => const Color(0xFFFCE7F3);
  @override
  Color get onPrimaryContainer => const Color(0xFF831843);
  @override
  Color get secondary => const Color(0xFFEC4899);
  @override
  Color get secondaryContainer => const Color(0xFFFFF1F5);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFFDF0F4);
  @override
  Color get background => const Color(0xFFFFF9FB);
  @override
  Color get onSurface => const Color(0xFF1F1218);
  @override
  Color get onSurfaceVariant => const Color(0xFF6B4C59);
  @override
  Color get outline => const Color(0xFFE5CAD6);
  @override
  Color get outlineVariant => const Color(0xFFF3E2E9);
}

/// Rojo y Blanco: alabastro nítido con rojo carmesí profesional (6.4:1 AA+).
class NanoCrimsonLightColors extends _TintedLightColors {
  const NanoCrimsonLightColors();

  @override
  Color get primary => const Color(0xFFB91C1C);
  @override
  Color get primaryContainer => const Color(0xFFFEE2E2);
  @override
  Color get onPrimaryContainer => const Color(0xFF7F1D1D);
  @override
  Color get secondary => const Color(0xFFEF4444);
  @override
  Color get secondaryContainer => const Color(0xFFFFF5F5);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFFEF2F2);
  @override
  Color get background => const Color(0xFFFFFAFA);
  @override
  Color get onSurface => const Color(0xFF1C1010);
  @override
  Color get onSurfaceVariant => const Color(0xFF6B4E4E);
  @override
  Color get outline => const Color(0xFFE7CACA);
  @override
  Color get outlineVariant => const Color(0xFFF5E1E1);
}

/// Cian y Blanco: blanco glaciar limpio con cian petróleo de alta lectura (5.3:1 AA+).
class NanoCyanLightColors extends _TintedLightColors {
  const NanoCyanLightColors();

  @override
  Color get primary => const Color(0xFF0E7490);
  @override
  Color get primaryContainer => const Color(0xFFCFFAFE);
  @override
  Color get onPrimaryContainer => const Color(0xFF164E63);
  @override
  Color get secondary => const Color(0xFF06B6D4);
  @override
  Color get secondaryContainer => const Color(0xFFF0FDFF);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFECFEFF);
  @override
  Color get background => const Color(0xFFF6FBFE);
  @override
  Color get onSurface => const Color(0xFF0C1A20);
  @override
  Color get onSurfaceVariant => const Color(0xFF44606C);
  @override
  Color get outline => const Color(0xFFC5E0EA);
  @override
  Color get outlineVariant => const Color(0xFFE0F0F6);
}
