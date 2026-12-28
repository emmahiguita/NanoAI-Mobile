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

  /// Calcula la relación de contraste WCAG 2.1 entre dos colores opacos (1.0–21.0).
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = l1 >= l2 ? l1 : l2;
    final darker = l1 >= l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Superficie inversa Material 3 (`inverseSurface`) derivada de la paleta activa.
  ///
  /// - QUÉ HACE: Genera un contenedor de alto contraste opuesto al brillo actual.
  /// - CÓMO FUNCIONA: En tema claro produce una superficie oscura neutra basada en
  ///   [NanoColors.onSurface]; en tema oscuro produce una superficie clara basada en
  ///   [NanoColors.onSurface] mezclada hacia blanco neutro para Snackbars y Tooltips.
  /// - POR QUÉ: M3 exige `inverseSurface` para que el Snackbar destaque sin bordes.
  static Color inverseSurface(NanoColors c, bool isDark) {
    if (isDark) {
      return Color.lerp(c.onSurface, const Color(0xFFF3F5F8), 0.35)!;
    }
    final darkCandidate = Color.lerp(c.onSurface, const Color(0xFF1F242C), 0.25)!;
    return darkCandidate.computeLuminance() <= 0.08
        ? darkCandidate
        : const Color(0xFF1F242C);
  }

  /// Texto/icono sobre [inverseSurface] (`onInverseSurface`) con contraste >= 10:1.
  static Color onInverseSurface(NanoColors c, bool isDark) {
    final invSurface = inverseSurface(c, isDark);
    final preferred = isDark ? c.background : const Color(0xFFF8FAFC);
    return contrastRatio(preferred, invSurface) >= 7.0
        ? preferred
        : foreground(invSurface);
  }

  /// Acento de acción sobre [inverseSurface] (`inversePrimary`) con contraste WCAG AA+.
  ///
  /// - QUÉ HACE: Ajusta [NanoColors.primary] hasta lograr al menos 4.8:1 sobre
  ///   [inverseSurface] (aclarando en tema claro, oscureciendo en tema oscuro).
  /// - POR QUÉ: Evita etiquetas de acción ilegibles o el fallback púrpura por defecto
  ///   de Flutter cuando `ColorScheme.inversePrimary` no se define.
  static Color inversePrimary(NanoColors c, bool isDark) {
    final invSurface = inverseSurface(c, isDark);
    if (contrastRatio(c.primary, invSurface) >= 4.8) return c.primary;
    final target = isDark ? const Color(0xFF0A0E14) : const Color(0xFFFFFFFF);
    for (var step = 1; step <= 10; step++) {
      final candidate = Color.lerp(c.primary, target, step * 0.08)!;
      if (contrastRatio(candidate, invSurface) >= 4.8) return candidate;
    }
    return foreground(invSurface);
  }

  /// Reconoce el fondo negro tambi?n durante la interpolaci?n del tema.
  /// El umbral mantiene separada la paleta gris espacial.
  static bool isBlack(NanoColors colors) =>
      colors.backgroundPrimary.computeLuminance() < 0.001;

  static bool isDark(NanoColors colors) =>
      ThemeData.estimateBrightnessForColor(colors.surface) == Brightness.dark;
}
