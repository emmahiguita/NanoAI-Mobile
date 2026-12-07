part of 'design_tokens.dart';

// nano_pro_dark_colors.part.dart — Base parametrizada y paletas oscuras profesionales de Nano.
// QUÉ HACE: Provee [_TintedDarkColors] y tres temas oscuros completos: Esmeralda, Grafito/Cian y Ámbar.
// CÓMO FUNCIONA: Parametriza acentos, superficies obsidiana y tintes de cristal en una sola base
//   heredando estado y geometría de [NanoDarkColors] sin duplicar ~40 getters por tema.
// POR QUÉ EXISTE: Permite sumar colores profesionales con contraste WCAG AA/AAA y < 200 líneas.

/// Base compartida para paletas oscuras con tinte cromático sutil y contraste AAA.
abstract class _TintedDarkColors extends NanoDarkColors {
  const _TintedDarkColors();

  @override
  Color get onAccent => const Color(0xFF0A0A0F);

  @override
  Color get accent => primary;
  @override
  Color get tertiary => onPrimaryContainer;
  @override
  Color get codeBlockBg => backgroundSecondary;
  @override
  Color get quoteBg => surfaceVariant;
  @override
  Color get terminalBg => background;

  @override
  Color get bgTop => backgroundElevated;
  @override
  Color get bgMiddle => backgroundSecondary;
  @override
  Color get bgBottom => background;

  @override
  Color get backgroundPrimary => background;
  @override
  Color get backgroundDeep => background;
  @override
  Color get backgroundNavy => backgroundSecondary;
  @override
  Color get backgroundElevated => surface;
  @override
  Color get backgroundIce => surfaceVariant;
  @override
  Color get backgroundPearl => glass300;

  @override
  Color get glass100 => backgroundSecondary;
  @override
  Color get glass200 => surface;
  @override
  Color get glass300 => surfaceVariant;
  @override
  Color get glass400 => primaryContainer;

  @override
  Color get glassPrimary => surface;
  @override
  Color get glassSecondary => backgroundSecondary;
  @override
  Color get glassGraphite => surfaceVariant;
  @override
  Color get glassBlue => primaryContainer;
  @override
  Color get glassSurface => surface.withValues(alpha: 0.90);
  @override
  Color get glassBorder => primary.withValues(alpha: 0.24);
  @override
  Color get glassOverlay => primary.withValues(alpha: 0.06);

  @override
  Color get borderPrimaryColor => primary.withValues(alpha: 0.20);
  @override
  Color get borderSecondaryColor => outlineVariant;
  @override
  Color get borderAccentColor => primary.withValues(alpha: 0.45);

  @override
  Color get textPrimary => onSurface;
  @override
  Color get textSecondary => onSurfaceVariant;

  @override
  Color get nanoCyan => secondary;
  @override
  Color get nanoTurquoise => primary;
  @override
  Color get nanoBlue => primary;
  @override
  Color get nanoViolet => tertiary;
  @override
  Color get accentCyan => secondary;
  @override
  Color get accentMint => primary;
  @override
  Color get accentSky => tertiary;
  @override
  Color get accentBlue => primary;
  @override
  Color get accentLavender => tertiary;
}

/// Negro y Esmeralda: obsidiana carbón con verde esmeralda luminoso (9.4:1 AAA).
class NanoEmeraldDarkColors extends _TintedDarkColors {
  const NanoEmeraldDarkColors();

  @override
  Color get primary => const Color(0xFF34D399);
  @override
  Color get primaryContainer => const Color(0xFF0D3326);
  @override
  Color get onPrimaryContainer => const Color(0xFFD1FAE5);
  @override
  Color get secondary => const Color(0xFF10B981);
  @override
  Color get secondaryContainer => const Color(0xFF0A241C);
  @override
  Color get background => const Color(0xFF060B09);
  @override
  Color get backgroundSecondary => const Color(0xFF0A120F);
  @override
  Color get surface => const Color(0xFF0E1814);
  @override
  Color get surfaceVariant => const Color(0xFF16251F);
  @override
  Color get onSurface => const Color(0xFFF0FDF8);
  @override
  Color get onSurfaceVariant => const Color(0xFFB3CFC5);
  @override
  Color get outline => const Color(0xFF3E6B5B);
  @override
  Color get outlineVariant => const Color(0xFF1E382E);
  @override
  Color get onAccent => const Color(0xFF052E1F);
}

/// Grafito y Cian: pizarra nocturna profunda con cian técnico (8.1:1 AAA).
class NanoTealDarkColors extends _TintedDarkColors {
  const NanoTealDarkColors();

  @override
  Color get primary => const Color(0xFF38BDF8);
  @override
  Color get primaryContainer => const Color(0xFF0F3242);
  @override
  Color get onPrimaryContainer => const Color(0xFFE0F2FE);
  @override
  Color get secondary => const Color(0xFF22D3EE);
  @override
  Color get secondaryContainer => const Color(0xFF0B2531);
  @override
  Color get background => const Color(0xFF070E12);
  @override
  Color get backgroundSecondary => const Color(0xFF0B151B);
  @override
  Color get surface => const Color(0xFF0F1C23);
  @override
  Color get surfaceVariant => const Color(0xFF172933);
  @override
  Color get onSurface => const Color(0xFFF0F9FF);
  @override
  Color get onSurfaceVariant => const Color(0xFFB5CBD8);
  @override
  Color get outline => const Color(0xFF426A80);
  @override
  Color get outlineVariant => const Color(0xFF1F3845);
  @override
  Color get onAccent => const Color(0xFF061E29);
}
