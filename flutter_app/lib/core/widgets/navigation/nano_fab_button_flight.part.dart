part of 'nano_fab_button.dart';

/// Conserva los umbrales del FAB y delega la trayectoria al rostro compartido.
extension _NanoFabButtonFlight on _NanoFabButtonState {
  /// Registra la geometría del FAB y empieza una nueva medición del gesto.
  void _startPan(DragStartDetails details) {
    if (_flight != null) return;
    _flight = ref
        .read(nanoOwlFlightProvider)
        .begin(context, _faceKey, widget.brightness, details);
    if (_flight == null) return;
    _thresholdReached = false;
  }

  /// Conserva la distancia para la conversión y envía el movimiento de este instante.
  void _updatePan(DragUpdateDetails details) {
    final flight = _flight;
    if (flight == null) return;
    final delta = flight.move(details);
    final reached =
        delta.dy <= _NanoFabButtonState._triggerUpDy ||
        delta.dx.abs() >= _NanoFabButtonState._triggerSideDx;
    if (reached && !_thresholdReached) HapticFeedback.selectionClick();
    _thresholdReached = reached;
  }

  /// Decide el destino con la misma distancia y velocidad de liberación del FAB.
  void _endPan(DragEndDetails details) {
    final flight = _flight;
    if (flight == null) return;
    final delta = flight.release(details);
    final current = flight.origin.center + delta;
    final screen = MediaQuery.sizeOf(context);
    final velocity = details.velocity.pixelsPerSecond;
    final reduced = NanoMotion.reduceMotion(context);
    _releasePan();
    if (delta.distance < 12) {
      flight.land(NanoOwlAnchorRole.dock, reduced: true, commit: _activate);
      return;
    }
    final shouldConvert =
        delta.dy <= _NanoFabButtonState._triggerUpDy ||
        velocity.dy < -200 ||
        current.dy < screen.height * .65 ||
        (delta.dx.abs() >= _NanoFabButtonState._triggerSideDx &&
            delta.dy <= 16);
    if (!shouldConvert) {
      flight.land(NanoOwlAnchorRole.dock, reduced: reduced);
      return;
    }
    final onRight = velocity.dx.abs() > 240
        ? velocity.dx > 0
        : current.dx >= screen.width * .56;
    final navigation = ref.read(nanoNavModeProvider.notifier);
    HapticFeedback.mediumImpact();
    flight.land(
      NanoOwlAnchorRole.drawerPanel,
      reduced: reduced,
      commit: () =>
          navigation.convertToDrawer(onRight: onRight, openPanel: true),
    );
  }

  /// Restaura el botón de origen si Flutter cancela el reconocimiento del gesto.
  void _cancelPan() {
    _flight?.land(
      NanoOwlAnchorRole.dock,
      reduced: NanoMotion.reduceMotion(context),
      cancelled: true,
    );
    _releasePan();
  }

  /// Deja el transporte en manos del overlay al finalizar el gesto local.
  void _releasePan() {
    _flight = null;
    _updateState(() => _pressed = false);
  }
}
