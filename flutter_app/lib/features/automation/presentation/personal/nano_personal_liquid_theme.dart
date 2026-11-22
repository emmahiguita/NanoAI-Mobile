// nano_personal_liquid_theme.dart — Paleta iOS Liquid Glass para Nano Personal.
// QUÉ HACE: Centraliza los tokens cromáticos lavanda/violeta en modo claro y oscuro.
// POR QUÉ: Permite aplicar la estética Liquid Glass solo en Nano Personal sin alterar el tema global.
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

@immutable
class NanoPersonalLiquidPalette {
  const NanoPersonalLiquidPalette({
    required this.isDark,
    required this.baseBackground,
    required this.lavenderWhite,
    required this.translucentLavender,
    required this.primaryViolet,
    required this.deepViolet,
    required this.darkViolet,
    required this.topHighlight,
    required this.primaryText,
    required this.secondaryText,
    required this.glassFillStart,
    required this.glassFillEnd,
    required this.crystalBorder,
    required this.softShadow,
    required this.successDot,
  });

  final bool isDark;
  final Color baseBackground;
  final Color lavenderWhite;
  final Color translucentLavender;
  final Color primaryViolet;
  final Color deepViolet;
  final Color darkViolet;
  final Color topHighlight;
  final Color primaryText;
  final Color secondaryText;
  final Color glassFillStart;
  final Color glassFillEnd;
  final Color crystalBorder;
  final Color softShadow;
  final Color successDot;

  /// Resuelve la paleta realista desde el tema activo sin colores morados fijos.
  static NanoPersonalLiquidPalette of(BuildContext context) {
    final c = NanoThemeExtension.of(context).colors;
    final isDark = NanoPaletteBrightness.isDark(c);
    return NanoPersonalLiquidPalette(
      isDark: isDark,
      baseBackground: c.backgroundPrimary,
      lavenderWhite: c.surfaceVariant.withValues(alpha: isDark ? 0.45 : 0.65),
      translucentLavender: c.primary.withValues(alpha: isDark ? 0.20 : 0.12),
      primaryViolet: c.primary,
      deepViolet: c.primary,
      darkViolet: c.onSurface,
      topHighlight: c.primary.withValues(alpha: isDark ? 0.24 : 0.14),
      primaryText: c.onSurface,
      secondaryText: c.onSurfaceVariant,
      glassFillStart: c.surface,
      glassFillEnd: c.backgroundElevated,
      crystalBorder: c.outlineVariant.withValues(alpha: isDark ? 0.22 : 0.30),
      softShadow: Colors.transparent,
      successDot: c.success,
    );
  }
}
