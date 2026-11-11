part of 'nano_fab_button.dart';

/// Gestiona la capa flotante y el vuelo del búho desde el FAB hacia el borde superior.
extension _NanoFabButtonFlight on _NanoFabButtonState {
  /// Desplaza el icono desde [start] hasta [end] y ejecuta [onDone] al aterrizar.
  void _flyTo({
    required Offset start,
    required Offset end,
    VoidCallback? onDone,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _resetDragState();
      onDone?.call();
      return;
    }
    _flightStart = start;
    _flightEnd = end;
    _dragging = false;
    _flying = true;
    final flight = _flight ??= (AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() => _flightEntry?.markNeedsBuild()));
    flight.forward(from: 0.0).whenCompleteOrCancel(() {
      if (!mounted || !identical(_flight, flight)) return;
      _resetDragState();
      onDone?.call();
    });
  }

  /// Inserta el rostro del búho en el Overlay raíz para que siga el dedo libremente.
  void _insertFlightOverlay() {
    _removeFlightOverlay();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final owlSize = widget.size;
    _flightEntry = OverlayEntry(
      builder: (_) {
        final t = Curves.easeOutCubic.transform(_flight?.value ?? 0);
        final center = _flying
            ? Offset.lerp(_flightStart, _flightEnd, t)!
            : (_originCenter + _dragDelta);
        return Positioned(
          left: center.dx - owlSize / 2,
          top: center.dy - owlSize / 2,
          width: owlSize,
          height: owlSize,
          child: IgnorePointer(
            child: NanoNavigationOwlFace(
              size: owlSize,
              brightness: widget.brightness,
              active: _thresholdReached || _flying,
              pressed: true,
            ),
          ),
        );
      },
    );
    overlay.insert(_flightEntry!);
  }

  /// Retira y libera la entrada al terminar o desmontar el dueño del vuelo.
  void _removeFlightOverlay() {
    final entry = _flightEntry;
    _flightEntry = null;
    entry?.remove();
    entry?.dispose();
  }

  /// Calcula la coordenada superior izquierda o derecha hacia donde aterriza el búho.
  Offset _calculateTopDestination(
    Size screen,
    MediaQueryData media, {
    required bool onRight,
  }) {
    final topY = media.padding.top + 32.0;
    final dx = onRight
        ? screen.width - media.padding.right - 36.0
        : media.padding.left + 36.0;
    return Offset(dx, topY);
  }
}
