part of 'design_tokens.dart';

// nano_atelier_light_colors.part.dart — Paletas claras profesionales Atelier de Nano AI.
//
// QUÉ HACE:
// Define 3 temas claros de diseño editorial y arquitectónico:
// [NanoCobaltLightColors] (Cobalto y Nube), [NanoSandLightColors] (Arena y Café) y
// [NanoBurgundyLightColors] (Burdeos y Marfil).
//
// CÓMO FUNCIONA:
// Extiende [_TintedLightColors] para conservar contraste nítido sobre tarjetas blancas,
// bordes sutiles y coherencia con Liquid Glass.
//
// POR QUÉ EXISTE:
// Aporta tonos claros ejecutivos, neutros cálidos y editoriales con contraste AA+/AAA (< 200 líneas).

/// Cobalto y Nube: blanco nube con azul cobalto corporativo de precisión (6.7:1 AA+).
class NanoCobaltLightColors extends _TintedLightColors {
  const NanoCobaltLightColors();

  @override
  Color get primary => const Color(0xFF1D4ED8);
  @override
  Color get primaryContainer => const Color(0xFFDBEAFE);
  @override
  Color get onPrimaryContainer => const Color(0xFF1E3A8A);
  @override
  Color get secondary => const Color(0xFF3B82F6);
  @override
  Color get secondaryContainer => const Color(0xFFEFF6FF);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFEBF2FD);
  @override
  Color get background => const Color(0xFFF6F9FE);
  @override
  Color get onSurface => const Color(0xFF0F172A);
  @override
  Color get onSurfaceVariant => const Color(0xFF475569);
  @override
  Color get outline => const Color(0xFFC5D5F0);
  @override
  Color get outlineVariant => const Color(0xFFDEE9FA);
}

/// Arena y Café: papel piedra cálido con espresso nogal de alta lectura (7.6:1 AAA).
class NanoSandLightColors extends _TintedLightColors {
  const NanoSandLightColors();

  @override
  Color get primary => const Color(0xFF6F4E37);
  @override
  Color get primaryContainer => const Color(0xFFF2E4D8);
  @override
  Color get onPrimaryContainer => const Color(0xFF422C1D);
  @override
  Color get secondary => const Color(0xFF9C6F4E);
  @override
  Color get secondaryContainer => const Color(0xFFFAF3EC);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF2ECE4);
  @override
  Color get background => const Color(0xFFF9F6F1);
  @override
  Color get onSurface => const Color(0xFF1E1713);
  @override
  Color get onSurfaceVariant => const Color(0xFF5E5148);
  @override
  Color get outline => const Color(0xFFD9CCC0);
  @override
  Color get outlineVariant => const Color(0xFFEAE1D8);
}

/// Burdeos y Marfil: porcelana marfil con vino burdeos editorial profundo (9.8:1 AAA).
class NanoBurgundyLightColors extends _TintedLightColors {
  const NanoBurgundyLightColors();

  @override
  Color get primary => const Color(0xFF881337);
  @override
  Color get primaryContainer => const Color(0xFFFCE7F0);
  @override
  Color get onPrimaryContainer => const Color(0xFF580C24);
  @override
  Color get secondary => const Color(0xFFBE185D);
  @override
  Color get secondaryContainer => const Color(0xFFFDF2F6);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF7ECEF);
  @override
  Color get background => const Color(0xFFFBF7F8);
  @override
  Color get onSurface => const Color(0xFF211016);
  @override
  Color get onSurfaceVariant => const Color(0xFF634852);
  @override
  Color get outline => const Color(0xFFE2C8D0);
  @override
  Color get outlineVariant => const Color(0xFFF0DFE5);
}
