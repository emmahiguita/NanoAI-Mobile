import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/nano_liquid_button_surface.dart';
import 'messaging_center/messaging_ambient_backdrop.dart';

part 'automation_visual_palette.part.dart';
part 'automation_visual_widgets.part.dart';

/// Lenguaje visual local de Automatización.
///
/// Diseño sobrio de inspiración iOS con colores calibrados en Claro y Oscuro.
enum AutomationVisualMode { system, lightGlass, dark }

abstract final class AutomationVisual {
  /// Acento del módulo: Azul iOS profesional para modo claro.
  static const lightAccent = Color(0xFF1D6FE8);

  static AutomationVisualMode modeFromSetting(String themeMode) =>
      switch (NanoThemeCatalog.themeModeFor(themeMode)) {
        ThemeMode.light => AutomationVisualMode.lightGlass,
        ThemeMode.dark => AutomationVisualMode.dark,
        ThemeMode.system => AutomationVisualMode.system,
      };

  /// Paleta semántica del módulo derivada del tema real de la aplicación.
  static AutomationVisualPalette of(BuildContext context) {
    final scoped = Theme.of(context).extension<AutomationVisualTheme>();
    if (scoped != null) return scoped.palette;
    return _paletteFor(context, AutomationVisualMode.system);
  }

  /// Usa tokens del tema activo para evitar fondos locales de otra paleta.
  static AutomationVisualPalette _paletteFor(
    BuildContext context,
    AutomationVisualMode mode,
  ) {
    final inherited = NanoThemeExtension.maybeOf(context);
    final colors =
        inherited?.colors ??
        switch (mode) {
          AutomationVisualMode.lightGlass => const NanoClassicLightColors(),
          AutomationVisualMode.dark => const NanoDarkColors(),
          AutomationVisualMode.system =>
            Theme.of(context).brightness == Brightness.dark
                ? const NanoDarkColors()
                : const NanoClassicLightColors(),
        };
    final isDark = NanoPaletteBrightness.isDark(colors);
    final themeExt = NanoThemeExtension.maybeOf(context);
    final glassOpacity = themeExt?.glassOpacity ?? 0.70;
    final glassClarity = themeExt?.glassClarity ?? 0.85;
    final glassEnabled = themeExt?.glassEnabled ?? true;

    final darkCardAlphaStart = !glassEnabled
        ? 1.0
        : ((0.18 + 0.65 * glassOpacity) * (1.15 - glassClarity * 0.40)).clamp(
            0.08,
            0.98,
          );
    final darkCardAlphaEnd = !glassEnabled
        ? 1.0
        : ((0.22 + 0.68 * glassOpacity) * (1.15 - glassClarity * 0.40)).clamp(
            0.10,
            0.98,
          );

    final lightCardAlphaStart = !glassEnabled
        ? 1.0
        : ((0.30 + 0.65 * glassOpacity) * (1.10 - glassClarity * 0.35)).clamp(
            0.12,
            0.98,
          );
    final lightCardAlphaEnd = !glassEnabled
        ? 1.0
        : ((0.25 + 0.65 * glassOpacity) * (1.10 - glassClarity * 0.35)).clamp(
            0.10,
            0.98,
          );

    final accentColor = colors.accent;

    return AutomationVisualPalette(
      resolvedColors: colors,
      isDark: isDark,
      accent: accentColor,
      onAccent: colors.onAccent,
      accentSoft: isDark
          ? accentColor.withValues(alpha: 0.16)
          : colors.primaryContainer,
      canvas: colors.background,
      surface: colors.surface,
      inputFill: isDark
          ? colors.surfaceVariant.withValues(alpha: 0.75)
          : colors.surfaceVariant,
      text: colors.onSurface,
      textMuted: colors.onSurfaceVariant,
      line: colors.outlineVariant,
      outline: colors.outline,
      cardStart: isDark
          ? colors.surfaceVariant.withValues(alpha: darkCardAlphaStart)
          : colors.surface.withValues(alpha: lightCardAlphaStart),
      cardEnd: isDark
          ? colors.backgroundSecondary.withValues(alpha: darkCardAlphaEnd)
          : colors.background.withValues(alpha: lightCardAlphaEnd),
      cardBorder: colors.outlineVariant,
      shadow: isDark ? const Color(0x35000000) : const Color(0x0A000000),
      shadowSoft: isDark ? const Color(0x20000000) : const Color(0x05000000),
      success: colors.success,
    );
  }

  static ThemeData theme(
    BuildContext context, {
    AutomationVisualMode mode = AutomationVisualMode.system,
  }) => _buildAutomationTheme(context, mode: mode);
}

/// Conserva la superficie Liquid Glass universal sobre el acento del módulo,
/// garantizando contraste WCAG legible para texto e iconos en modo claro y oscuro.
FilledButtonThemeData _automationFilledButtonTheme(
  ThemeData base,
  AutomationVisualPalette visual,
) {
  final isDarkAccent =
      ThemeData.estimateBrightnessForColor(visual.accent) == Brightness.dark;
  final readableFg = isDarkAccent ? Colors.white : const Color(0xFF0F172A);
  final disabledFg = readableFg.withValues(alpha: 0.55);
  final fgProp = WidgetStateProperty.resolveWith<Color>(
    (states) => states.contains(WidgetState.disabled) ? disabledFg : readableFg,
  );
  return FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: visual.accent,
      foregroundColor: readableFg,
      iconColor: readableFg,
      elevation: 0,
      shadowColor: Colors.transparent,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: base.textTheme.labelLarge,
    ).copyWith(
      foregroundColor: fgProp,
      iconColor: fgProp,
      backgroundBuilder: (_, states, child) => NanoLiquidButtonSurface(
        colors: visual.resolvedColors,
        isDark: visual.isDark,
        radius: 16,
        accentOverride: visual.accent,
        disabled: states.contains(WidgetState.disabled),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}

/// Extensión de tema que expone [AutomationVisualPalette] a los widgets de automatización.
@immutable
class AutomationVisualTheme extends ThemeExtension<AutomationVisualTheme> {
  const AutomationVisualTheme({required this.palette});

  final AutomationVisualPalette palette;

  @override
  AutomationVisualTheme copyWith({AutomationVisualPalette? palette}) =>
      AutomationVisualTheme(palette: palette ?? this.palette);

  @override
  AutomationVisualTheme lerp(
    covariant ThemeExtension<AutomationVisualTheme>? other,
    double t,
  ) => other is AutomationVisualTheme
      ? AutomationVisualTheme(palette: palette.lerp(other.palette, t))
      : this;
}
