import 'package:flutter/widgets.dart';

/// Coordina el botón global con las cabeceras que se ven dentro del Navigator.
/// Publica después del frame para agrupar altas y bajas durante una transición.
class NanoDrawerHeaderRegistry extends ChangeNotifier {
  final _visibleHeaders = <Object>{};
  bool _published = false;
  bool _scheduled = false;
  bool _disposed = false;

  bool get hasVisibleHeader => _published;

  /// Cada cabecera solo puede registrar o retirar su propia presencia.
  void setVisible(Object owner, bool visible) {
    if (_disposed) return;
    final changed = visible
        ? _visibleHeaders.add(owner)
        : _visibleHeaders.remove(owner);
    if (!changed || _scheduled) return;
    _scheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed || _published == _visibleHeaders.isNotEmpty) return;
      _published = _visibleHeaders.isNotEmpty;
      notifyListeners();
    });
    binding.ensureVisualUpdate();
  }

  /// Invalida publicaciones pendientes al desmontar el viewport.
  @override
  void dispose() {
    _disposed = true;
    _visibleHeaders.clear();
    super.dispose();
  }
}

/// Comparte con la página la misma decisión que usa el botón flotante.
class NanoDrawerHeaderScope extends InheritedWidget {
  const NanoDrawerHeaderScope({
    super.key,
    required this.registry,
    required this.inlineEnabled,
    required this.drawerVisible,
    required super.child,
  });

  final NanoDrawerHeaderRegistry registry;
  final bool inlineEnabled;
  final bool drawerVisible;

  static NanoDrawerHeaderScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NanoDrawerHeaderScope>();

  @override
  bool updateShouldNotify(NanoDrawerHeaderScope oldWidget) =>
      registry != oldWidget.registry ||
      inlineEnabled != oldWidget.inlineEnabled ||
      drawerVisible != oldWidget.drawerVisible;
}
