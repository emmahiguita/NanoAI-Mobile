part of 'nano_navigation_panel.dart';

/// Convierte con gesto horizontal o ascendente deliberado; cancelar restaura la cápsula.
extension _NanoNavigationPanelGestures on _NanoFloatingNavigationFrameState {
  /// Inicia una medición nueva; un gesto cancelado no contamina el siguiente.
  void _startHorizontalDrag() {
    _idleTimer?.cancel();
    _dragOffset = Offset.zero;
    _dragPosition = null;
  }

  /// Conserva ambos ejes completos: truncar dy convertía diagonales en horizontales.
  void _updateHorizontalDrag(DragUpdateDetails event) {
    _dragOffset += event.delta;
    _dragPosition = event.globalPosition;
  }

  /// Cierra el foco al ocultar escritura y conserva el borrador de su propietario.
  void _toggleSearch() {
    _idleTimer?.cancel();
    final closing = _panelMode == _NanoPanelMode.search;
    if (closing) FocusManager.instance.primaryFocus?.unfocus();
    setState(
      () => _panelMode = closing
          ? _NanoPanelMode.navigation
          : _NanoPanelMode.search,
    );
  }

  /// Recupera el drawer en el lado hacia donde se deslizó la barra inferior.
  void _finishHorizontalDrag() {
    final delta = _dragOffset;
    final pos = _dragPosition;
    if (pos == null && delta == Offset.zero) return;
    _cancelHorizontalDrag();
    if (ref.read(nanoNavModeProvider).isDrawerMode ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        !isNanoDrawerGesture(delta.dx, delta.dy)) {
      return;
    }
    _idleTimer?.cancel();
    HapticFeedback.selectionClick();
    final width = MediaQuery.sizeOf(context).width;
    final onRight = delta.dx.abs() >= 48
        ? delta.dx > 0
        : (pos != null && pos.dx >= width * 0.56);
    ref
        .read(nanoNavModeProvider.notifier)
        .convertToDrawer(onRight: onRight, openPanel: true);
  }

  /// Restablece la cápsula flotante sin cambiar destinos, editor o modo de navegación.
  void _cancelHorizontalDrag() => setState(() {
    _dragOffset = Offset.zero;
    _dragPosition = null;
  });
}
