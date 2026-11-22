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
}
