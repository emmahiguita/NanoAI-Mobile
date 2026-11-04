part of 'nano_drawer_drop_button.dart';

/// Gestiona la inserción y cálculo de la trayectoria de vuelo hacia el FAB o esquinas superiores.
extension _NanoDrawerDropFlight on _NanoDrawerDropButtonState {
  /// Ofrece la misma conversión del gesto desde el menú de acciones accesibles.
  Map<CustomSemanticsAction, VoidCallback>? get _restoreBarActions {
    final restore = widget.onRestoreBar;
    if (restore == null) return null;
    return {
      const CustomSemanticsAction(label: 'Convertir en barra inferior'):
          restore,
    };
  }

  /// Confirma la conversión solo al aterrizar. Desmontar el botón cancela el vuelo.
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
    _flight.forward(from: 0.0).whenCompleteOrCancel(() {
      if (!mounted || !_flight.isCompleted) return;
      _resetDragState();
      onDone?.call();
    });
  }

  /// Inserta la superficie en el Overlay raíz para mover el búho libremente por la pantalla.
  void _insertFlightOverlay(OverlayState overlay) {
    _removeFlightOverlay();
    final owlSize = widget.size - 2;
    _flightEntry = OverlayEntry(
      builder: (_) {
        final t = Curves.easeOutCubic.transform(_flight.value);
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
              brightness: _brightness,
              active: _thresholdReached || _flying,
              pressed: true,
            ),
          ),
        );
      },
    );
    overlay.insert(_flightEntry!);
  }

  /// Retira y libera la entrada del Overlay al cancelar o concluir el vuelo.
  void _removeFlightOverlay() {
    final entry = _flightEntry;
    _flightEntry = null;
    entry?.remove();
    entry?.dispose();
  }

  /// Calcula la posición final donde reside el FAB de la barra inferior.
  Offset _calculateFabDestination(Size screen, MediaQueryData media) {
    final dockW = (screen.width - 36.0).clamp(310.0, 396.0);
    final landscape = screen.width > screen.height;
    final bottomGap =
        media.padding.bottom +
        (landscape ? kNanoDockGapLandscape : kNanoDockGapPortrait);
    return Offset(
      (screen.width + dockW) / 2 - 26.0,
      screen.height - bottomGap - 28.0,
    );
  }

  /// Calcula la coordenada superior izquierda o derecha al cambiar el lado del botón.
  Offset _calculateTopSideDestination(
    Size screen,
    MediaQueryData media, {
    required bool onRight,
    required double originY,
  }) {
    final half = widget.size / 2;
    final dx = onRight
        ? screen.width - media.padding.right - 20.0 - half
        : media.padding.left + 20.0 + half;
    return Offset(dx, originY);
  }
}
