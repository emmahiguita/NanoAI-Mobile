part of 'nano_drawer_drop_button.dart';

/// Conserva las decisiones del drawer y comparte el movimiento del personaje.
extension _NanoDrawerDropFlight on _NanoDrawerDropButtonState {
  /// Empieza el gesto desde la posición renderizada del acceso o la cabecera.
  void _startPan(DragStartDetails details) {
    if (_flight != null) return;
    _flight = ref
        .read(nanoOwlFlightProvider)
        .begin(context, _faceKey, Theme.of(context).brightness, details);
    if (_flight == null) return;
    _thresholdReached = false;
  }

  /// Sigue el dedo y conserva la respuesta háptica del umbral de navegación.
  void _updatePan(DragUpdateDetails details) {
    final flight = _flight;
    if (flight == null) return;
    final delta = flight.move(details);
    final reached =
        delta.dy >= _NanoDrawerDropButtonState._triggerDy ||
        delta.dx.abs() >= _NanoDrawerDropButtonState._triggerDx;
    if (reached && !_thresholdReached) HapticFeedback.selectionClick();
    _thresholdReached = reached;
  }

  /// Mantiene la prioridad vertical y los umbrales originales al soltar.
  void _endPan(DragEndDetails details) {
    final flight = _flight;
    if (flight == null) return;
    final overlayCtx =
        Overlay.maybeOf(context, rootOverlay: true)?.context ?? context;
    final screen = MediaQuery.sizeOf(overlayCtx);
    final delta = flight.release(details);
    final current = flight.origin.center + delta;
    final velocity = details.velocity.pixelsPerSecond;
    final restore = widget.onRestoreBar;
    final crossedMiddle =
        flight.origin.center.dy <= screen.height * .52 &&
        current.dy > screen.height * .52;
    final changeSide = widget.onSideChange;
    final horizontalDominant =
        delta.dx.abs() > delta.dy.abs() * 1.15 &&
        (delta.dx.abs() >= _NanoDrawerDropButtonState._triggerDx ||
            velocity.dx.abs() > 220);
    final shouldSwap = changeSide != null && horizontalDominant;
    final shouldRestore =
        !shouldSwap &&
        restore != null &&
        (delta.dy >= _NanoDrawerDropButtonState._triggerDy ||
            velocity.dy > 240 ||
            crossedMiddle);
    final reduced = NanoMotion.reduceMotion(context);
    _flight = null;
    _setPressed(false);
    if (shouldRestore) {
      HapticFeedback.mediumImpact();
      flight.land(NanoOwlAnchorRole.dock, reduced: reduced, commit: restore);
    } else if (shouldSwap) {
      final onRight = velocity.dx.abs() > 220
          ? velocity.dx > 0
          : current.dx >= screen.width / 2;
      HapticFeedback.selectionClick();
      flight.land(
        widget.role,
        reduced: reduced,
        commit: () => changeSide(onRight),
      );
    } else {
      flight.land(widget.role, reduced: reduced);
    }
  }

  /// Restaura la cara de origen y termina su reacción si el gesto se interrumpe.
  void _cancelPan() {
    _flight?.land(
      widget.role,
      reduced: NanoMotion.reduceMotion(context),
      cancelled: true,
    );
    _flight = null;
    _setPressed(false);
  }
}
