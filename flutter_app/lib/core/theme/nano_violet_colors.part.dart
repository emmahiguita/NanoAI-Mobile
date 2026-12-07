part of 'design_tokens.dart';

// nano_violet_colors.part.dart — Paletas profesionales Negro y Violeta / Violeta y Blanco.
// QUÉ HACE: Define [NanoVioletDarkColors] (obsidiana amatista + violeta lavanda #A78BFA) y
//   [NanoVioletLightColors] (porcelana + violeta real #6D28D9) con todos sus roles completos.
// CÓMO FUNCIONA: Extiende [_TintedDarkColors] y [_TintedLightColors] para garantizar armonía en
//   fondos, vidrios, reflejos, terminal y contraste WCAG AA/AAA sin herencia azul o gris.
// POR QUÉ EXISTE: Corrige la paleta violeta que había quedado reemplazada por gris pizarra.

/// Negro y Violeta: obsidiana amatista profunda con violeta lavanda profesional (6.9:1 / 18.2:1).
class NanoVioletDarkColors extends _TintedDarkColors {
  const NanoVioletDarkColors();

  @override
  Color get primary => const Color(0xFFA78BFA);
  @override
  Color get primaryContainer => const Color(0xFF2E1F56);
  @override
  Color get onPrimaryContainer => const Color(0xFFEDE9FE);
  @override
  Color get secondary => const Color(0xFF8B5CF6);
  @override
  Color get secondaryContainer => const Color(0xFF21173D);
  @override
  Color get tertiary => const Color(0xFFC4B5FD);
  @override
  Color get background => const Color(0xFF09070F);
  @override
  Color get backgroundSecondary => const Color(0xFF0E0B18);
  @override
  Color get surface => const Color(0xFF130F1E);
  @override
  Color get surfaceVariant => const Color(0xFF1B162B);
  @override
  Color get onSurface => const Color(0xFFF5F3FF);
  @override
  Color get onSurfaceVariant => const Color(0xFFC4BEDA);
  @override
  Color get outline => const Color(0xFF65568C);
  @override
  Color get outlineVariant => const Color(0xFF2E2646);
  @override
  Color get onAccent => const Color(0xFF0F0A1E);
}

/// Violeta y Blanco: porcelana luminosa con violeta real ejecutivo (7.1:1 AAA).
class NanoVioletLightColors extends _TintedLightColors {
  const NanoVioletLightColors();

  @override
  Color get primary => const Color(0xFF6D28D9);
  @override
  Color get primaryContainer => const Color(0xFFEDE9FE);
  @override
  Color get onPrimaryContainer => const Color(0xFF3B0764);
  @override
  Color get secondary => const Color(0xFF7C3AED);
  @override
  Color get secondaryContainer => const Color(0xFFF5F3FF);
  @override
  Color get tertiary => const Color(0xFF5B21B6);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF2EFFA);
  @override
  Color get background => const Color(0xFFFAF9FE);
  @override
  Color get onSurface => const Color(0xFF0F172A);
  @override
  Color get onSurfaceVariant => const Color(0xFF475569);
  @override
  Color get outline => const Color(0xFFCFC5E6);
  @override
  Color get outlineVariant => const Color(0xFFE6E0F4);
}
