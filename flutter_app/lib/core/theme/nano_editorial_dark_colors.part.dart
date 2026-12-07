part of 'design_tokens.dart';

// nano_editorial_dark_colors.part.dart — Paletas oscuras editoriales no redundantes de Nano AI.
//
// QUÉ HACE:
// Define 3 familias cromáticas oscuras ausentes en el espectro previo:
// [NanoIndigoDarkColors] (Índigo ~240°), [NanoSageDarkColors] (Oliva/Salvia ~115°) y
// [NanoEspressoDarkColors] (Café/Bronce cálido neutro).
//
// CÓMO FUNCIONA:
// Extiende [_TintedDarkColors] para heredar tokens vítreos, semánticos (error/éxito/aviso)
// y reglas de contraste sin duplicar propiedades base.
//
// POR QUÉ EXISTE:
// Completa la rueda cromática oscura con contraste verificado >= 6.8:1 (AA+/AAA)
// manteniendo cada archivo debajo de 200 líneas (SRP).

/// Índigo Nocturno: azul medianoche profundo con índigo luminoso (6.8:1 AA+).
class NanoIndigoDarkColors extends _TintedDarkColors {
  const NanoIndigoDarkColors();

  @override
  Color get primary => const Color(0xFF818CF8);
  @override
  Color get primaryContainer => const Color(0xFF1E2258);
  @override
  Color get onPrimaryContainer => const Color(0xFFE0E7FF);
  @override
  Color get secondary => const Color(0xFF6366F1);
  @override
  Color get secondaryContainer => const Color(0xFF16193E);
  @override
  Color get background => const Color(0xFF070811);
  @override
  Color get backgroundSecondary => const Color(0xFF0D0F1D);
  @override
  Color get surface => const Color(0xFF121424);
  @override
  Color get surfaceVariant => const Color(0xFF1C2038);
  @override
  Color get onSurface => const Color(0xFFEEF2FF);
  @override
  Color get onSurfaceVariant => const Color(0xFFB4B9D6);
  @override
  Color get outline => const Color(0xFF474E80);
  @override
  Color get outlineVariant => const Color(0xFF252A4A);
  @override
  Color get onAccent => const Color(0xFF0D1033);
}

/// Bosque y Salvia: carbón botánico oscuro con oliva salvia sereno (10.2:1 AAA).
class NanoSageDarkColors extends _TintedDarkColors {
  const NanoSageDarkColors();

  @override
  Color get primary => const Color(0xFF8FB387);
  @override
  Color get primaryContainer => const Color(0xFF253614);
  @override
  Color get onPrimaryContainer => const Color(0xFFECFCCB);
  @override
  Color get secondary => const Color(0xFF71976A);
  @override
  Color get secondaryContainer => const Color(0xFF1A270E);
  @override
  Color get background => const Color(0xFF080C07);
  @override
  Color get backgroundSecondary => const Color(0xFF0E140C);
  @override
  Color get surface => const Color(0xFF131B11);
  @override
  Color get surfaceVariant => const Color(0xFF1E2A1B);
  @override
  Color get onSurface => const Color(0xFFF4F9EE);
  @override
  Color get onSurfaceVariant => const Color(0xFFB8C7AE);
  @override
  Color get outline => const Color(0xFF4F6642);
  @override
  Color get outlineVariant => const Color(0xFF293622);
  @override
  Color get onAccent => const Color(0xFF142108);
}

/// Café y Bronce: espresso tostado profundo con bronce cepillado (8.0:1 AAA).
class NanoEspressoDarkColors extends _TintedDarkColors {
  const NanoEspressoDarkColors();

  @override
  Color get primary => const Color(0xFFD4A373);
  @override
  Color get primaryContainer => const Color(0xFF422C1A);
  @override
  Color get onPrimaryContainer => const Color(0xFFFAEDDF);
  @override
  Color get secondary => const Color(0xFFB88454);
  @override
  Color get secondaryContainer => const Color(0xFF2E1E12);
  @override
  Color get background => const Color(0xFF0C0907);
  @override
  Color get backgroundSecondary => const Color(0xFF140F0C);
  @override
  Color get surface => const Color(0xFF1B1511);
  @override
  Color get surfaceVariant => const Color(0xFF28201A);
  @override
  Color get onSurface => const Color(0xFFFAF3EC);
  @override
  Color get onSurfaceVariant => const Color(0xFFCBBBA9);
  @override
  Color get outline => const Color(0xFF6B5340);
  @override
  Color get outlineVariant => const Color(0xFF382B20);
  @override
  Color get onAccent => const Color(0xFF241509);
}
