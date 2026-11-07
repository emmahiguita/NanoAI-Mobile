/// Escala de página compartida por el selector y la aplicación de zoom CSS.
abstract final class BrowserZoomRange {
  static const minimum = 0.05;
  static const maximum = 5.0;
  static const normal = 1.0;

  /// Evita enviar valores fuera de rango o no numéricos al WebView.
  static double normalize(double scale) =>
      scale.isFinite ? scale.clamp(minimum, maximum) : normal;
}
