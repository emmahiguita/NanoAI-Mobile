part of 'design_tokens.dart';

// nano_atelier_dark_colors.part.dart — Paletas oscuras profesionales Atelier de Nano AI.
//
// QUÉ HACE:
// Define 3 temas oscuros completos de precisión visual:
// [NanoCobaltDarkColors] (Cobalto OLED), [NanoJadeDarkColors] (Jade y Basalto) y
// [NanoCopperDarkColors] (Cobre y Carbón).
//
// CÓMO FUNCIONA:
// Extiende [_TintedDarkColors] heredando tokens de cristal, estados semánticos y
// superficies base para garantizar coherencia en toda la aplicación.
//
// POR QUÉ EXISTE:
// Ofrece alternativas OLED puras, minerales y metálicas cálidas con contraste AAA
// manteniendo cada archivo por debajo de 200 líneas (SRP).

/// Cobalto OLED: negro puro OLED con azul cobalto eléctrico de alto contraste (AAA).
class NanoCobaltDarkColors extends _TintedDarkColors {
  const NanoCobaltDarkColors();

  @override
  Color get primary => const Color(0xFF60A5FA);
  @override
  Color get primaryContainer => const Color(0xFF132A52);
  @override
  Color get onPrimaryContainer => const Color(0xFFDBEAFE);
  @override
  Color get secondary => const Color(0xFF3B82F6);
  @override
  Color get secondaryContainer => const Color(0xFF0D1D3B);
  @override
  Color get background => const Color(0xFF000000);
  @override
  Color get backgroundSecondary => const Color(0xFF070A12);
  @override
  Color get surface => const Color(0xFF0D1320);
  @override
  Color get surfaceVariant => const Color(0xFF162033);
  @override
  Color get onSurface => const Color(0xFFF8FAFC);
  @override
  Color get onSurfaceVariant => const Color(0xFFB4C3D9);
  @override
  Color get outline => const Color(0xFF3B527A);
  @override
  Color get outlineVariant => const Color(0xFF1C2A45);
  @override
  Color get onAccent => const Color(0xFF07162E);
}

/// Jade y Basalto: carbón volcánico mineral con jade menta sereno (AAA).
class NanoJadeDarkColors extends _TintedDarkColors {
  const NanoJadeDarkColors();

  @override
  Color get primary => const Color(0xFF5EEAD4);
  @override
  Color get primaryContainer => const Color(0xFF133834);
  @override
  Color get onPrimaryContainer => const Color(0xFFCCFBF1);
  @override
  Color get secondary => const Color(0xFF2DD4BF);
  @override
  Color get secondaryContainer => const Color(0xFF0E2926);
  @override
  Color get background => const Color(0xFF0A0D0C);
  @override
  Color get backgroundSecondary => const Color(0xFF111615);
  @override
  Color get surface => const Color(0xFF171E1C);
  @override
  Color get surfaceVariant => const Color(0xFF222C29);
  @override
  Color get onSurface => const Color(0xFFF2FAF8);
  @override
  Color get onSurfaceVariant => const Color(0xFFB5C9C4);
  @override
  Color get outline => const Color(0xFF47635D);
  @override
  Color get outlineVariant => const Color(0xFF263834);
  @override
  Color get onAccent => const Color(0xFF052622);
}

/// Cobre y Carbón: grafito neutro mate con cobre metálico bruñido (AAA).
class NanoCopperDarkColors extends _TintedDarkColors {
  const NanoCopperDarkColors();

  @override
  Color get primary => const Color(0xFFF59E6C);
  @override
  Color get primaryContainer => const Color(0xFF452414);
  @override
  Color get onPrimaryContainer => const Color(0xFFFFEDD5);
  @override
  Color get secondary => const Color(0xFFE07A47);
  @override
  Color get secondaryContainer => const Color(0xFF30190E);
  @override
  Color get background => const Color(0xFF0D0B0A);
  @override
  Color get backgroundSecondary => const Color(0xFF151210);
  @override
  Color get surface => const Color(0xFF1D1917);
  @override
  Color get surfaceVariant => const Color(0xFF2B2522);
  @override
  Color get onSurface => const Color(0xFFFAF5F2);
  @override
  Color get onSurfaceVariant => const Color(0xFFCBBDB5);
  @override
  Color get outline => const Color(0xFF6B5549);
  @override
  Color get outlineVariant => const Color(0xFF3B2E27);
  @override
  Color get onAccent => const Color(0xFF2B1206);
}
