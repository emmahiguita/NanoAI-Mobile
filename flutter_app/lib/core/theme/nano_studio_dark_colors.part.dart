part of 'design_tokens.dart';

// nano_studio_dark_colors.part.dart — Paletas oscuras profesionales Studio de Nano AI.
//
// QUÉ HACE:
// Define 3 temas oscuros completos orientados a sesiones prolongadas de ingeniería y lectura:
// [NanoNordicDarkColors] (Nórdico Polar), [NanoAbyssalDarkColors] (Océano Abisal) y
// [NanoWineDarkColors] (Vino y Ónix con acento oro rosa).
//
// CÓMO FUNCIONA:
// Extiende [_TintedDarkColors] para heredar tokens vítreos, semánticos y de borde
// sin duplicar el contrato completo de [NanoColors].
//
// POR QUÉ EXISTE:
// Amplía el catálogo de Apariencia con familias sobrias de alto contraste WCAG AAA
// manteniendo la modularidad estricta (< 200 líneas, SRP).

/// Nórdico Polar: pizarra ártica mate con azul glaciar sereno de alta lectura (AAA).
class NanoNordicDarkColors extends _TintedDarkColors {
  const NanoNordicDarkColors();

  @override
  Color get primary => const Color(0xFF7CC4FA);
  @override
  Color get primaryContainer => const Color(0xFF1A334B);
  @override
  Color get onPrimaryContainer => const Color(0xFFE0F2FE);
  @override
  Color get secondary => const Color(0xFF5FA8D3);
  @override
  Color get secondaryContainer => const Color(0xFF142538);
  @override
  Color get background => const Color(0xFF0E131B);
  @override
  Color get backgroundSecondary => const Color(0xFF141B26);
  @override
  Color get surface => const Color(0xFF1A2230);
  @override
  Color get surfaceVariant => const Color(0xFF243044);
  @override
  Color get onSurface => const Color(0xFFF0F4F8);
  @override
  Color get onSurfaceVariant => const Color(0xFFB3C2D4);
  @override
  Color get outline => const Color(0xFF475B75);
  @override
  Color get outlineVariant => const Color(0xFF28364A);
  @override
  Color get onAccent => const Color(0xFF071A29);
}

/// Océano Abisal: azul marino profundo con turquesa bioluminiscente técnico (AAA).
class NanoAbyssalDarkColors extends _TintedDarkColors {
  const NanoAbyssalDarkColors();

  @override
  Color get primary => const Color(0xFF2DD4BF);
  @override
  Color get primaryContainer => const Color(0xFF0D383A);
  @override
  Color get onPrimaryContainer => const Color(0xFFCCFBF1);
  @override
  Color get secondary => const Color(0xFF14B8A6);
  @override
  Color get secondaryContainer => const Color(0xFF09272B);
  @override
  Color get background => const Color(0xFF040D1A);
  @override
  Color get backgroundSecondary => const Color(0xFF081629);
  @override
  Color get surface => const Color(0xFF0D1F38);
  @override
  Color get surfaceVariant => const Color(0xFF152D4F);
  @override
  Color get onSurface => const Color(0xFFE6F4F1);
  @override
  Color get onSurfaceVariant => const Color(0xFFA7C4CE);
  @override
  Color get outline => const Color(0xFF335B73);
  @override
  Color get outlineVariant => const Color(0xFF19354F);
  @override
  Color get onAccent => const Color(0xFF042622);
}

/// Vino y Ónix: borgoña nocturno ejecutivo con acento oro rosa champán (AAA).
class NanoWineDarkColors extends _TintedDarkColors {
  const NanoWineDarkColors();

  @override
  Color get primary => const Color(0xFFEAB396);
  @override
  Color get primaryContainer => const Color(0xFF47212B);
  @override
  Color get onPrimaryContainer => const Color(0xFFFDF0E9);
  @override
  Color get secondary => const Color(0xFFD68C8E);
  @override
  Color get secondaryContainer => const Color(0xFF30151D);
  @override
  Color get background => const Color(0xFF11070A);
  @override
  Color get backgroundSecondary => const Color(0xFF1A0B10);
  @override
  Color get surface => const Color(0xFF231016);
  @override
  Color get surfaceVariant => const Color(0xFF331821);
  @override
  Color get onSurface => const Color(0xFFFCF2F4);
  @override
  Color get onSurfaceVariant => const Color(0xFFD3B4BC);
  @override
  Color get outline => const Color(0xFF704552);
  @override
  Color get outlineVariant => const Color(0xFF3E202B);
  @override
  Color get onAccent => const Color(0xFF29120A);
}
