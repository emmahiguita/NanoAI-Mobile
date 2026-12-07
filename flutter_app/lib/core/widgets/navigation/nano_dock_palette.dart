import 'package:flutter/material.dart';
import '../../theme/design_tokens.dart';

/// QUÉ HACE: Provee los colores de superficie, texto e indicador del dock flotante.
/// CÓMO FUNCIONA: Lee [NanoThemeExtension] y [ColorScheme] del contexto activo,
/// con respaldo neutro si algún árbol aislado carece de extensión temática.
/// POR QUÉ: Permite que los 11 temas universales tiñan de forma coherente el dock y su lente.
abstract final class NanoDockPalette {
  static const darkSurface = Color(0xFF171719);
  static const lightSurface = Color(0xFFF9F9FA);
  static const darkForeground = Color(0xFFFAFAFA);
  static const lightForeground = Color(0xFF202023);
  static const darkSecondary = Color(0xFFB8B8BE);
  static const lightSecondary = Color(0xFF626268);

  /// Superficie base translúcida del dock integrada con el tema activo.
  static Color surface(BuildContext context, Brightness brightness) {
    final ext = NanoThemeExtension.maybeOf(context)?.colors;
    if (ext != null) {
      return Color.lerp(ext.surface, ext.surfaceVariant, 0.25) ?? ext.surface;
    }
    return Theme.of(context).colorScheme.surface;
  }

  /// Tinta principal de iconos y etiquetas seleccionadas sobre el dock.
  static Color foreground(BuildContext context, Brightness brightness) {
    final ext = NanoThemeExtension.maybeOf(context)?.colors;
    if (ext != null) return ext.onSurface;
    return Theme.of(context).colorScheme.onSurface;
  }

  /// Tinta secundaria legible para pestañas en reposo sobre el dock.
  static Color secondary(BuildContext context, Brightness brightness) {
    final ext = NanoThemeExtension.maybeOf(context)?.colors;
    if (ext != null) return ext.onSurfaceVariant;
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  /// Acento activo de navegación alineado con la paleta universal seleccionada.
  static Color accent(BuildContext context, Brightness brightness) {
    final ext = NanoThemeExtension.maybeOf(context)?.colors;
    if (ext != null) return ext.primary;
    return Theme.of(context).colorScheme.primary;
  }

  /// Tinte de la lente elástica que sigue la pestaña seleccionada en la cápsula.
  static Color lensTint(BuildContext context, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final fg = foreground(context, brightness);
    final acc = accent(context, brightness);
    return Color.lerp(fg, acc, dark ? 0.42 : 0.30) ?? fg;
  }
}
