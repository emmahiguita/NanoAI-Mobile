part of 'design_tokens.dart';

/// Clasifica el material por su luminancia real. Gris espacial implementa
/// NanoColors, no hereda NanoDarkColors: comprobar el tipo lo trataba como claro.
/// También funciona durante la interpolación animada entre dos paletas.
abstract final class NanoPaletteBrightness {
  /// Elige el texto de mayor contraste sobre un acento opaco. Evita heredar
  /// colores claros/oscuros predeterminados que pertenecen a otra paleta.
  static Color foreground(Color background) {
    final luminance = background.computeLuminance();
    final blackContrast = (luminance + .05) / .05;
    final whiteContrast = 1.05 / (luminance + .05);
    return blackContrast >= whiteContrast ? Colors.black : Colors.white;
  }

  /// Ajusta el acento de botones principales en modo oscuro para garantizar
  /// contraste >= 5.0:1 con texto claro y evitar etiquetas negras sobre pasteles.
  static Color buttonAccent(Color accent, bool isDark) {
    if (!isDark) return accent;
    var candidate = accent;
    for (var step = 1; step <= 6; step++) {
      final whiteContrast = 1.05 / (candidate.computeLuminance() + .05);
      if (whiteContrast >= 5.0) return candidate;
      candidate = Color.lerp(accent, Colors.black, step * 0.10)!;
    }
    return candidate;
  }

  /// Devuelve el color de texto para botones principales usando [buttonAccent].
  static Color buttonForeground(Color accent, bool isDark) =>
      foreground(buttonAccent(accent, isDark));

  /// Reconoce el fondo negro tambi?n durante la interpolaci?n del tema.
  /// El umbral mantiene separada la paleta gris espacial.
  static bool isBlack(NanoColors colors) =>
      colors.backgroundPrimary.computeLuminance() < 0.001;

  static bool isDark(NanoColors colors) =>
      ThemeData.estimateBrightnessForColor(colors.surface) == Brightness.dark;
}
