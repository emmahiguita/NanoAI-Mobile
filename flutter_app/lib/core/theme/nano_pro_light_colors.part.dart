part of 'design_tokens.dart';

// nano_pro_light_colors.part.dart — Base parametrizada y paleta clara cálida profesional.
// QUÉ HACE: Provee [_TintedLightColors] y [NanoWarmLightColors] (Marfil y Ámbar anti-fatiga).
// CÓMO FUNCIONA: Parametriza acentos, fondos cálidos y reflejos sobre [NanoClassicLightColors].
// POR QUÉ EXISTE: Completa la oferta clara profesional sin duplicar tokens (< 120 líneas, SRP).

/// Base compartida para variantes claras con identidad cromática armonizada.
abstract class _TintedLightColors extends NanoClassicLightColors {
  const _TintedLightColors();

  @override
  Color get accent => primary;
  @override
  Color get onAccent => const Color(0xFFFFFFFF);
  @override
  Color get tertiary => secondary;
  @override
  Color get terminalGreen => primary;
  @override
  Color get codeBlockBg => surfaceVariant;
  @override
  Color get quoteBg => secondaryContainer;
  @override
  Color get terminalBg => background;

  @override
  Color get bgTop => surface;
  @override
  Color get bgMiddle => background;
  @override
  Color get bgBottom => surfaceVariant;

  @override
  Color get backgroundPrimary => background;
  @override
  Color get backgroundSecondary => secondaryContainer;
  @override
  Color get backgroundElevated => surface;
  @override
  Color get backgroundIce => primaryContainer;
  @override
  Color get backgroundPearl => background;
  @override
  Color get backgroundDeep => outlineVariant;
  @override
  Color get backgroundNavy => primaryContainer;

  @override
  Color get glass100 => secondaryContainer;
  @override
  Color get glass200 => surface;
  @override
  Color get glass300 => primaryContainer;
  @override
  Color get glass400 => background;

  @override
  Color get glassPrimary => surface;
  @override
  Color get glassSecondary => background;
  @override
  Color get glassGraphite => surfaceVariant;
  @override
  Color get glassBlue => primaryContainer;
  @override
  Color get glassOverlay => primary.withValues(alpha: 0.05);

  @override
  Color get borderSecondaryColor => outlineVariant;
  @override
  Color get borderAccentColor => primary.withValues(alpha: 0.35);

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
  Color get nanoViolet => secondary;
  @override
  Color get accentCyan => secondary;
  @override
  Color get accentMint => primary;
  @override
  Color get accentSky => primary;
  @override
  Color get accentBlue => primary;
  @override
  Color get accentLavender => secondary;
}

/// Marfil y Ámbar: papel cálido anti-fatiga visual con bronce legible (5.0:1 AA+).
class NanoWarmLightColors extends _TintedLightColors {
  const NanoWarmLightColors();

  @override
  Color get primary => const Color(0xFFB45309);
  @override
  Color get primaryContainer => const Color(0xFFFEF3C7);
  @override
  Color get onPrimaryContainer => const Color(0xFF78350F);
  @override
  Color get secondary => const Color(0xFFD97706);
  @override
  Color get secondaryContainer => const Color(0xFFFFFBEB);
  @override
  Color get surface => const Color(0xFFFFFFFF);
  @override
  Color get surfaceVariant => const Color(0xFFF3EFE6);
  @override
  Color get background => const Color(0xFFFAF7F2);
  @override
  Color get onSurface => const Color(0xFF1C1917);
  @override
  Color get onSurfaceVariant => const Color(0xFF57534E);
  @override
  Color get outline => const Color(0xFFD6CFC2);
  @override
  Color get outlineVariant => const Color(0xFFE8E2D6);
}
