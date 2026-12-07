part of 'design_tokens.dart';

// nano_expressive_dark_colors.part.dart — Paletas oscuras expresivas profesionales de Nano AI.
// QUÉ HACE: Define Negro y Rosa, Negro y Carmesí, Negro y Coral y Negro y Plata.
// CÓMO FUNCIONA: Extiende [_TintedDarkColors] heredando tokens vítreos y semánticos sin duplicación.
// POR QUÉ EXISTE: Amplía la gama oscura con colores cálidos, rosados, rojos y monocromo (< 200 líneas).

/// Negro y Rosa: obsidiana rosada con acento fucsia luminoso (7.4:1 AAA).
class NanoRoseDarkColors extends _TintedDarkColors {
  const NanoRoseDarkColors();

  @override
  Color get primary => const Color(0xFFDF7A9F);
  @override
  Color get primaryContainer => const Color(0xFF4C1633);
  @override
  Color get onPrimaryContainer => const Color(0xFFFCE7F3);
  @override
  Color get secondary => const Color(0xFFC25C82);
  @override
  Color get secondaryContainer => const Color(0xFF361025);
  @override
  Color get background => const Color(0xFF0B070A);
  @override
  Color get backgroundSecondary => const Color(0xFF120C10);
  @override
  Color get surface => const Color(0xFF181015);
  @override
  Color get surfaceVariant => const Color(0xFF241720);
  @override
  Color get onSurface => const Color(0xFFFDF2F8);
  @override
  Color get onSurfaceVariant => const Color(0xFFD4B4C4);
  @override
  Color get outline => const Color(0xFF7A4260);
  @override
  Color get outlineVariant => const Color(0xFF3D2130);
  @override
  Color get onAccent => const Color(0xFF2A0819);
}

/// Negro y Carmesí: obsidiana rubí con acento rojo coral legible (6.7:1 AA+).
class NanoCrimsonDarkColors extends _TintedDarkColors {
  const NanoCrimsonDarkColors();

  @override
  Color get primary => const Color(0xFFE25D6A);
  @override
  Color get primaryContainer => const Color(0xFF4A1416);
  @override
  Color get onPrimaryContainer => const Color(0xFFFEE2E2);
  @override
  Color get secondary => const Color(0xFFC94452);
  @override
  Color get secondaryContainer => const Color(0xFF330E10);
  @override
  Color get background => const Color(0xFF0B0707);
  @override
  Color get backgroundSecondary => const Color(0xFF130B0C);
  @override
  Color get surface => const Color(0xFF190F10);
  @override
  Color get surfaceVariant => const Color(0xFF261618);
  @override
  Color get onSurface => const Color(0xFFFEF2F2);
  @override
  Color get onSurfaceVariant => const Color(0xFFD4B5B5);
  @override
  Color get outline => const Color(0xFF7A3F42);
  @override
  Color get outlineVariant => const Color(0xFF3D2021);
  @override
  Color get onAccent => const Color(0xFF290708);
}

/// Negro y Coral: carbón cálido con acento terracota vibrante (8.2:1 AAA).
class NanoCoralDarkColors extends _TintedDarkColors {
  const NanoCoralDarkColors();

  @override
  Color get primary => const Color(0xFFE0835A);
  @override
  Color get primaryContainer => const Color(0xFF4A230D);
  @override
  Color get onPrimaryContainer => const Color(0xFFFFEDD5);
  @override
  Color get secondary => const Color(0xFFC66841);
  @override
  Color get secondaryContainer => const Color(0xFF33180A);
  @override
  Color get background => const Color(0xFF0C0806);
  @override
  Color get backgroundSecondary => const Color(0xFF140E0B);
  @override
  Color get surface => const Color(0xFF1B130F);
  @override
  Color get surfaceVariant => const Color(0xFF291C16);
  @override
  Color get onSurface => const Color(0xFFFFF7ED);
  @override
  Color get onSurfaceVariant => const Color(0xFFD4BFB0);
  @override
  Color get outline => const Color(0xFF7A533D);
  @override
  Color get outlineVariant => const Color(0xFF3D2A1F);
  @override
  Color get onAccent => const Color(0xFF261105);
}

/// Negro y Plata: monocromo OLED puro con acento platino ejecutivo (15.2:1 AAA).
class NanoSilverDarkColors extends _TintedDarkColors {
  const NanoSilverDarkColors();

  @override
  Color get primary => const Color(0xFFE4E4E7);
  @override
  Color get primaryContainer => const Color(0xFF27272A);
  @override
  Color get onPrimaryContainer => const Color(0xFFFAFAFA);
  @override
  Color get secondary => const Color(0xFFA1A1AA);
  @override
  Color get secondaryContainer => const Color(0xFF1E1E22);
  @override
  Color get background => const Color(0xFF060608);
  @override
  Color get backgroundSecondary => const Color(0xFF0C0C0F);
  @override
  Color get surface => const Color(0xFF121216);
  @override
  Color get surfaceVariant => const Color(0xFF1D1D22);
  @override
  Color get onSurface => const Color(0xFFFAFAFA);
  @override
  Color get onSurfaceVariant => const Color(0xFFA1A1AA);
  @override
  Color get outline => const Color(0xFF52525B);
  @override
  Color get outlineVariant => const Color(0xFF27272E);
  @override
  Color get onAccent => const Color(0xFF09090B);
}
