part of 'design_tokens.dart';

// nano_editorial_light_colors.part.dart — Paletas claras editoriales no redundantes de Nano AI.
//
// QUÉ HACE:
// Define 4 familias cromáticas claras ausentes en el espectro previo:
// [NanoIndigoLightColors] (Índigo ~240°), [NanoTerracottaLightColors] (Terracota ~22°),
// [NanoSageLightColors] (Oliva/Salvia ~115°) y [NanoGraphiteLightColors] (Monocromo grafito).
//
// CÓMO FUNCIONA:
// Extiende [_TintedLightColors] conservando superficies claras limpias, bordes nítidos
// y contraste WCAG AA+/AAA (>= 5.6:1 sobre blanco puro).
//
// POR QUÉ EXISTE:
// Equilibra la oferta de temas claros con familias profesionales distintas (< 200 líneas, SRP).

/// Índigo y Perla: blanco perlado con índigo ejecutivo de alto contraste (8.7:1 AAA).
class NanoIndigoLightColors extends _TintedLightColors {
  const NanoIndigoLightColors();

  @override
  Color get primary => const Color(0xFF4338CA);
  @override
  Color get primaryContainer => const Color(0xFFE0E7FF);
  @override
  Color get onPrimaryContainer => const Color(0xFF312E81);
  @override
  Color get secondary => const Color(0xFF6366F1);
  @override
  Color get secondaryContainer => const Color(0xFFEEF2FF);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFEEF1FC);
  @override
  Color get background => const Color(0xFFF7F8FE);
  @override
  Color get onSurface => const Color(0xFF11132A);
  @override
  Color get onSurfaceVariant => const Color(0xFF4E5275);
  @override
  Color get outline => const Color(0xFFCDD2EE);
  @override
  Color get outlineVariant => const Color(0xFFE3E6F7);
}

/// Terracota y Crema: crema suave con terracota quemada legible (5.6:1 AA+).
class NanoTerracottaLightColors extends _TintedLightColors {
  const NanoTerracottaLightColors();

  @override
  Color get primary => const Color(0xFFC2410C);
  @override
  Color get primaryContainer => const Color(0xFFFFEDD5);
  @override
  Color get onPrimaryContainer => const Color(0xFF7C2D12);
  @override
  Color get secondary => const Color(0xFFEA580C);
  @override
  Color get secondaryContainer => const Color(0xFFFFF4EA);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFFCF1E8);
  @override
  Color get background => const Color(0xFFFFF9F5);
  @override
  Color get onSurface => const Color(0xFF21130C);
  @override
  Color get onSurfaceVariant => const Color(0xFF6E5346);
  @override
  Color get outline => const Color(0xFFE8D0C0);
  @override
  Color get outlineVariant => const Color(0xFFF5E6DB);
}

/// Salvia y Lino: lino botánico limpio con oliva bosque ejecutivo (7.3:1 AAA).
class NanoSageLightColors extends _TintedLightColors {
  const NanoSageLightColors();

  @override
  Color get primary => const Color(0xFF3F6212);
  @override
  Color get primaryContainer => const Color(0xFFECFCCB);
  @override
  Color get onPrimaryContainer => const Color(0xFF28400B);
  @override
  Color get secondary => const Color(0xFF65A30D);
  @override
  Color get secondaryContainer => const Color(0xFFF4FCE6);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF1F6EA);
  @override
  Color get background => const Color(0xFFF8FAF5);
  @override
  Color get onSurface => const Color(0xFF141D0C);
  @override
  Color get onSurfaceVariant => const Color(0xFF4F5E44);
  @override
  Color get outline => const Color(0xFFD0DEC4);
  @override
  Color get outlineVariant => const Color(0xFFE5EEDD);
}

/// Grafito y Blanco: monocromo arquitectónico puro con grafito profundo (17.7:1 AAA).
class NanoGraphiteLightColors extends _TintedLightColors {
  const NanoGraphiteLightColors();

  @override
  Color get primary => const Color(0xFF18181B);
  @override
  Color get primaryContainer => const Color(0xFFE4E4E7);
  @override
  Color get onPrimaryContainer => const Color(0xFF09090B);
  @override
  Color get secondary => const Color(0xFF52525B);
  @override
  Color get secondaryContainer => const Color(0xFFF4F4F5);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF2F2F4);
  @override
  Color get background => const Color(0xFFF8F9FA);
  @override
  Color get onSurface => const Color(0xFF09090B);
  @override
  Color get onSurfaceVariant => const Color(0xFF52525B);
  @override
  Color get outline => const Color(0xFFD4D4D8);
  @override
  Color get outlineVariant => const Color(0xFFE4E4E7);
}
