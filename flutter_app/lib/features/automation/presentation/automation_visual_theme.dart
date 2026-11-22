import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/nano_liquid_button_surface.dart';
import 'package:nanoai/features/home/buho_wallpaper.dart';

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
      switch (themeMode) {
        'Azul y Blanco' ||
        'Claro' ||
        'Violeta y Blanco' ||
        'Esmeralda y Blanco' ||
        'Clásico' => AutomationVisualMode.lightGlass,
        'Negro y Azul' ||
        'Oscuro' ||
        'Negro y Violeta' ||
        'Gris Espacial' ||
        'Grisáceo' ||
        'Opaco' => AutomationVisualMode.dark,
        _ => AutomationVisualMode.system,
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
      // Claro: fondo #F5F5F7, superficie #FFFFFF, texto #1D1D1F, secundario #595960.
      // Oscuro: fondo #111113, superficie #1C1C1E, texto #F5F5F7, secundario #B5B5BC.
      canvas: isDark ? colors.background : const Color(0xFFF5F5F7),
      surface: isDark ? colors.surfaceVariant : Colors.white,
      inputFill: isDark
          ? colors.surfaceVariant.withValues(alpha: 0.75)
          : const Color(0xFFF5F5F7),
      text: isDark ? colors.onSurface : const Color(0xFF1D1D1F),
      textMuted: isDark ? colors.onSurfaceVariant : const Color(0xFF595960),
      line: isDark ? colors.outlineVariant : const Color(0xFFE5E5EA),
      outline: isDark ? colors.outline : const Color(0xFFD1D1D6),
      cardStart: isDark
          ? colors.surfaceVariant.withValues(alpha: darkCardAlphaStart)
          : Colors.white.withValues(alpha: lightCardAlphaStart),
      cardEnd: isDark
          ? colors.backgroundSecondary.withValues(alpha: darkCardAlphaEnd)
          : const Color(0xFFF5F5F7).withValues(alpha: lightCardAlphaEnd),
      cardBorder: isDark ? colors.outlineVariant : const Color(0xFFE5E5EA),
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

/// Conserva la superficie Liquid Glass universal sobre el acento del módulo.
FilledButtonThemeData _automationFilledButtonTheme(
  ThemeData base,
  AutomationVisualPalette visual,
) => FilledButtonThemeData(
  style: FilledButton.styleFrom(
    backgroundColor: visual.accent,
    foregroundColor: visual.onAccent,
    elevation: 0,
    shadowColor: Colors.transparent,
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: base.textTheme.labelLarge,
  ).copyWith(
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
