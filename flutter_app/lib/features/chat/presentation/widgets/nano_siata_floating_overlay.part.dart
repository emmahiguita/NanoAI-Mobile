part of 'nano_siata_floating_window.dart';

/// Modo de visualización de la ventana flotante estilo iOS.
enum NanoFloatingMode { pill, window }

/// Gestor de overlay para la ventana flotante interactiva del mapa.
class NanoSiataFloatingOverlay {
  static OverlayEntry? _currentEntry;
  static bool get isShowing => _currentEntry != null;

  /// Inserta (o reemplaza) la ventana PiP flotante en el `Overlay` raíz de forma segura.
  /// Usa `Overlay.maybeOf` para evitar cuadros rojos "No Overlay" si el contexto está desmontado.
  static void show(BuildContext context, {NanoMapTarget? target}) {
    hide();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _currentEntry = OverlayEntry(
      builder: (_) => NanoSiataFloatingWindow(target: target),
    );
    overlay.insert(_currentEntry!);
  }

  /// Retira la ventana flotante activa si existe.
  static void hide() {
    _currentEntry?.remove();
    _currentEntry = null;
  }

  /// Alterna la visibilidad de la ventana flotante PiP.
  static void toggle(BuildContext context, {NanoMapTarget? target}) {
    isShowing ? hide() : show(context, target: target);
  }

  /// Limita la posición respetando Dynamic Island, notch y Home Indicator de iOS/Android.
  static Offset clampPosition(Offset pos, Size size, EdgeInsets pad, double w, double h) {
    final minX = pad.left + 8.0;
    final maxX = (size.width - w - pad.right - 8.0).clamp(minX, double.infinity);
    final minY = pad.top + 8.0;
    final maxY = (size.height - h - pad.bottom - 12.0).clamp(minY, double.infinity);
    return Offset(pos.dx.clamp(minX, maxX), pos.dy.clamp(minY, maxY));
  }

  /// Calcula el borde horizontal más cercano para anclaje magnético estilo PiP iOS.
  static Offset snapToNearestEdge(Offset pos, Size size, EdgeInsets pad, double w) {
    final minX = pad.left + 8.0;
    final maxX = (size.width - w - pad.right - 8.0).clamp(minX, double.infinity);
    final snappedX = (pos.dx + w / 2) < size.width / 2 ? minX : maxX;
    return Offset(snappedX, pos.dy);
  }
}
