import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import '../widgets/nano_liquid_button_surface.dart';
import 'design_tokens.dart';
import 'nano_transitions.dart';
part 'app_theme_typography.part.dart';
part 'app_theme_controls.part.dart';
part 'app_theme_surfaces.part.dart';
part 'app_theme_ios_transitions.part.dart';

/// Tema global: la paleta define el brillo, el texto y los controles.
class AppTheme {
  static ThemeData _base(
    NanoColors c, {
    bool glassEnabled = true,
    double glassOpacity = 0.70,
    double glassClarity = 0.85,
    double glassBlur = 18.0,
  }) {
    final isDark = NanoPaletteBrightness.isDark(c);
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final textTheme = _buildNanoTextTheme(c);
    final invSurface = NanoPaletteBrightness.inverseSurface(c, isDark);
    final onInvSurface = NanoPaletteBrightness.onInverseSurface(c, isDark);
    final invPrimary = NanoPaletteBrightness.inversePrimary(c, isDark);
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: isIos ? null : 'Inter',
      visualDensity: VisualDensity.adaptivePlatformDensity,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: isDark
          ? ColorScheme.dark(
              primary: c.primary,
              onPrimary: c.onAccent,
              primaryContainer: c.primaryContainer,
              onPrimaryContainer: c.onPrimaryContainer,
              secondary: c.secondary,
              onSecondary: NanoPaletteBrightness.foreground(c.secondary),
              secondaryContainer: c.secondaryContainer,
              onSecondaryContainer: c.onSurface,
              surface: c.surface,
              surfaceContainerLowest: c.backgroundDeep,
              surfaceContainer: c.surfaceVariant,
              surfaceContainerLow: c.backgroundPrimary,
              surfaceContainerHigh: c.backgroundElevated,
              surfaceContainerHighest: c.backgroundPearl,
              surfaceDim: c.backgroundSecondary,
              surfaceBright: c.surfaceVariant,
              onSurface: c.onSurface,
              onSurfaceVariant: c.onSurfaceVariant,
              outline: c.outline,
              outlineVariant: c.outlineVariant,
              error: c.error,
              onError: NanoPaletteBrightness.foreground(c.error),
              tertiary: c.tertiary,
              onTertiary: NanoPaletteBrightness.foreground(c.tertiary),
              inverseSurface: invSurface,
              onInverseSurface: onInvSurface,
              inversePrimary: invPrimary,
            )
          : ColorScheme.light(
              primary: c.primary,
              onPrimary: c.onAccent,
              primaryContainer: c.primaryContainer,
              onPrimaryContainer: c.onPrimaryContainer,
              secondary: c.secondary,
              onSecondary: NanoPaletteBrightness.foreground(c.secondary),
              secondaryContainer: c.secondaryContainer,
              onSecondaryContainer: c.onSurface,
              surface: c.surface,
              surfaceContainer: c.backgroundElevated,
              surfaceContainerLow: c.backgroundPrimary,
              surfaceContainerHigh: c.surfaceVariant,
              surfaceContainerHighest: c.surfaceVariant,
              onSurface: c.onSurface,
              onSurfaceVariant: c.onSurfaceVariant,
              outline: c.outline,
              outlineVariant: c.outlineVariant,
              tertiary: c.tertiary,
              error: c.error,
              onError: NanoPaletteBrightness.foreground(c.error),
              inverseSurface: invSurface,
              onInverseSurface: onInvSurface,
              inversePrimary: invPrimary,
            ),
      // Fondo real de la paleta activa en cualquier tema (claro u oscuro);
      // las pantallas con fondo decorativo propio declaran Colors.transparent.
      scaffoldBackgroundColor: c.background,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primaryColor: c.primary,
        textTheme: CupertinoTextThemeData(
          primaryColor: c.primary,
          textStyle: textTheme.bodyMedium,
          navTitleTextStyle: textTheme.titleMedium,
          navLargeTitleTextStyle: textTheme.headlineMedium,
          actionTextStyle: textTheme.labelLarge?.copyWith(color: c.primary),
        ),
      ),
      iconTheme: IconThemeData(color: c.onSurface, size: 24),
      splashFactory: isIos
          ? NoSplash.splashFactory
          : InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: NanoPredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: _NanoIosPageTransitionsBuilder(),
        },
      ),
      extensions: [
        NanoThemeExtension(
          colors: c,
          glassEnabled: glassEnabled,
          glassOpacity: glassOpacity,
          glassClarity: glassClarity,
          glassBlur: glassBlur,
        ),
      ],
    );
    return _nanoThemeControls(_nanoThemeSurfaces(base, c, isDark), c, isDark);
  }

  /// Construye un tema dinámico con los parámetros ópticos de GlassSurface
  static ThemeData buildTheme(
    NanoColors c, {
    bool glassEnabled = true,
    double glassOpacity = 0.70,
    double glassClarity = 0.85,
    double glassBlur = 18.0,
  }) => _base(
    c,
    glassEnabled: glassEnabled,
    glassOpacity: glassOpacity,
    glassClarity: glassClarity,
    glassBlur: glassBlur,
  );

  /// Tema claro: paleta blanco y verde esmeralda / frost, superficies limpias de alto contraste.
  static final light = _base(const NanoLightColors());

  /// Tema clásico / azul: paleta blanco y azul profesional de alto contraste.
  static final classic = _base(const NanoClassicLightColors());

  /// Tema opaco / grisáceo: titanio pizarra mate, grafito y acentos metálicos (Space Gray).
  static final spaceGray = _base(const NanoSpaceGrayColors());

  /// Tema Negro y Azul: cristal pizarra y texto claro.
  static final dark = _base(const NanoBlueDarkColors());

  static final systemLight = _base(const NanoSystemLightColors());

  static final systemDark = _base(const NanoSystemDarkColors());
}
