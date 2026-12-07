part of 'design_tokens.dart';

// nano_theme_catalog.part.dart — Catálogo canónico universal de temas de Nano AI.
// QUÉ HACE: Centraliza IDs, alias heredados, iconos, descripciones, ThemeMode y paletas light/dark.
// CÓMO FUNCIONA: Expone [NanoThemeCatalog.all] y los resolutores [normalize], [themeModeFor],
//   [darkColorsFor] y [lightColorsFor] como única fuente de verdad para toda la app.
// POR QUÉ EXISTE: Elimina la duplicación del switch de temas en Settings, Router, App, Chat y Panel.

/// Especificación inmutable de un tema universal de Nano.
class NanoThemeSpec {
  const NanoThemeSpec({
    required this.id,
    required this.sublabel,
    required this.description,
    required this.icon,
    required this.themeMode,
    required this.previewBg,
    required this.previewAccent,
    this.darkColors,
    this.lightColors,
  });

  final String id;
  final String sublabel;
  final String description;
  final IconData icon;
  final ThemeMode themeMode;
  final Color previewBg;
  final Color previewAccent;
  final NanoColors? darkColors;
  final NanoColors? lightColors;

  bool get isDarkTheme => themeMode == ThemeMode.dark;
  bool get isLightTheme => themeMode == ThemeMode.light;
}

/// Fuente única de verdad para todos los temas universales de Nano AI.
abstract final class NanoThemeCatalog {
  static const String defaultId = 'Negro y Azul';

  static final List<NanoThemeSpec> all = <NanoThemeSpec>[
    ..._nanoDarkThemeSpecs,
    ..._nanoLightThemeSpecs,
    _nanoSystemThemeSpec,
  ];

  /// Normaliza identificadores y alias legados al ID canónico vigente.
  static String normalize(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return defaultId;
    switch (value) {
      case 'Oscuro':
        return 'Negro y Azul';
      case 'Claro':
        return 'Azul y Blanco';
      case 'Grisáceo' || 'Opaco' || 'Clásico':
        return 'Gris Espacial';
    }
    for (final spec in all) {
      if (spec.id == value) return spec.id;
    }
    return defaultId;
  }

  static NanoThemeSpec specFor(String? raw) {
    final id = normalize(raw);
    return all.firstWhere((spec) => spec.id == id, orElse: () => all.first);
  }

  static ThemeMode themeModeFor(String? raw) => specFor(raw).themeMode;

  static NanoColors darkColorsFor(String? raw) =>
      specFor(raw).darkColors ?? const NanoBlueDarkColors();

  static NanoColors lightColorsFor(String? raw) =>
      specFor(raw).lightColors ?? const NanoClassicLightColors();
}
