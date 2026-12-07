part of 'design_tokens.dart';

// nano_pro_gold_colors.part.dart — Paleta oscura Negro y Oro de Nano AI.
// QUÉ HACE: Define [NanoGoldDarkColors] sobre [_TintedDarkColors] con contraste AAA (11.1:1).
// CÓMO FUNCIONA: Sobrescribe solo los tokens base de acento y superficies cálidas obsidiana.
// POR QUÉ EXISTE: Separa esta paleta para mantener `nano_pro_dark_colors.part.dart` < 200 líneas (SRP).

/// Negro y Oro: obsidiana cálida con acento ámbar dorado ejecutivo (11.1:1 AAA).
class NanoGoldDarkColors extends _TintedDarkColors {
  const NanoGoldDarkColors();

  @override
  Color get primary => const Color(0xFFD4AF37);
  @override
  Color get primaryContainer => const Color(0xFF3D2D0A);
  @override
  Color get onPrimaryContainer => const Color(0xFFFEF3C7);
  @override
  Color get secondary => const Color(0xFFB8922E);
  @override
  Color get secondaryContainer => const Color(0xFF291F09);
  @override
  Color get background => const Color(0xFF0B0907);
  @override
  Color get backgroundSecondary => const Color(0xFF110E0B);
  @override
  Color get surface => const Color(0xFF17130E);
  @override
  Color get surfaceVariant => const Color(0xFF221C14);
  @override
  Color get onSurface => const Color(0xFFFFFBEB);
  @override
  Color get onSurfaceVariant => const Color(0xFFD1C5B0);
  @override
  Color get outline => const Color(0xFF705B35);
  @override
  Color get outlineVariant => const Color(0xFF362C1B);
  @override
  Color get onAccent => const Color(0xFF1A1102);
}
