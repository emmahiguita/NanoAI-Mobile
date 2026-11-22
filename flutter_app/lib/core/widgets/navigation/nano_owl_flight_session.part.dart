part of 'nano_owl_flight.dart';

/// Propaga la dirección instantánea del dedo y conserva el anclaje al soltar.
class NanoOwlFlight {
  NanoOwlFlight._(
    this._owner,
    this._overlay,
    this.origin,
    this._brightness,
    this._pointerDown,
    this._lastEventAt,
  ) : _bounds = ValueNotifier(origin),
      _lastPointer = _pointerDown;

  final NanoOwlFlightCoordinator _owner;
  final OverlayState _overlay;
  final Rect origin;
  final Brightness _brightness;
  final ValueNotifier<Rect> _bounds;
  final _landing = ValueNotifier<NanoOwlAnchorRole?>(null);
  final _elapsed = Stopwatch()..start();
  final Offset _pointerDown;
  OverlayEntry? _entry;
  Offset _lastPointer;
  Offset _velocity = Offset.zero;
  Offset _lastReportedLook = Offset.zero;
  Duration? _lastReportedAt;
  Duration? _lastEventAt;
  Duration? _lastWallAt;
  Duration? _lastReversal;
  int _horizontalSign = 0;
  int _reversals = 0;
  bool _cancelled = false;

  /// El overlay mantiene la misma instancia visual desde el gesto al aterrizaje.
  void _insert() {
    _entry = OverlayEntry(builder: (_) => _NanoOwlFlightView(flight: this));
    _overlay.insert(_entry!);
    _owner._living.reportGestureMotion(this, Offset.zero);
  }

  /// Sigue al puntero en el overlay y filtra el ruido sin aplazar una inversión.
  Offset move(DragUpdateDetails details) {
    final pointer = _owner._pointerInOverlay(_overlay, details.globalPosition);
    if (_entry == null || _landing.value != null || pointer == null) {
      return _lastPointer - _pointerDown;
    }
    final delta = pointer - _lastPointer;
    final displacement = pointer - _pointerDown;
    _lastPointer = pointer;
    _bounds.value = origin.shift(displacement);
    final now = _elapsed.elapsed;
    final eventAt = details.sourceTimeStamp;
    final eventBefore = _lastEventAt;
    final wallBefore = _lastWallAt;
    final interval =
        eventAt != null && eventBefore != null && eventAt > eventBefore
        ? eventAt - eventBefore
        : (wallBefore == null
              ? const Duration(milliseconds: 16)
              : now - wallBefore);
    _lastEventAt = eventAt;
    _lastWallAt = now;
    final dt = (interval.inMicroseconds / 1e6).clamp(.004, .080);
    final raw = delta / dt;
    final reversing = raw.dx * _velocity.dx + raw.dy * _velocity.dy <= 0;
    _velocity = reversing
        ? raw
        : Offset.lerp(_velocity, raw, 1 - math.exp(-dt / .018))!;
    var shook = false;
    if (raw.dx.abs() > 165) {
      final sign = raw.dx.isNegative ? -1 : 1;
      if (_horizontalSign != 0 && sign != _horizontalSign) {
        final previous = _lastReversal;
        _lastReversal = now;
        _reversals = previous != null && now - previous < _shakeWindow
            ? _reversals + 1
            : 1;
        shook = _reversals == 3;
      }
      _horizontalSign = sign;
    }
    final look = _owlMovementLook(_velocity);
    // Filtra muestras táctiles de 120–240 Hz para no emitir rebuilds globales
    // en Riverpod en cada sub-píxel, manteniendo _bounds.value 1:1 con el dedo.
    final sinceReport = _lastReportedAt == null
        ? const Duration(milliseconds: 16)
        : now - _lastReportedAt!;
    if (shook ||
        sinceReport >= const Duration(milliseconds: 16) &&
            (look - _lastReportedLook).distanceSquared >= 0.0016) {
      _lastReportedAt = now;
      _lastReportedLook = look;
      _owner._living.reportGestureMotion(this, look, shakeDetected: shook);
    }
    return displacement;
  }

  static const _shakeWindow = Duration(milliseconds: 220);

  /// Conserva la posición de liberación y evita lanzar después de una pausa.
  Offset release(DragEndDetails details) {
    final lastSample = _lastWallAt;
    if (lastSample == null ||
        _elapsed.elapsed - lastSample > const Duration(milliseconds: 72) ||
        details.velocity.pixelsPerSecond == Offset.zero) {
      _velocity = Offset.zero;
    }
    final pointer = _owner._pointerInOverlay(_overlay, details.globalPosition);
    final displacement = (pointer ?? _lastPointer) - _pointerDown;
    _bounds.value = origin.shift(displacement);
    return displacement;
  }

  /// Aplica la navegación una vez y cede la llegada al anclaje visible.
  void land(
    NanoOwlAnchorRole role, {
    required bool reduced,
    VoidCallback? commit,
    bool cancelled = false,
  }) {
    if (_entry == null || _landing.value != null) return;
    if (reduced) {
      _owner._finish(this, cancelled: cancelled);
      commit?.call();
      return;
    }
    _cancelled = cancelled;
    if (cancelled) _velocity = Offset.zero;
    _landing.value = role;
    commit?.call();
  }

  /// Descarta el gesto si su botón se desmonta encargado aún del arrastre.
  void abandon() {
    if (_entry == null || _landing.value != null) return;
    scheduleMicrotask(() => _owner._finish(this));
  }

  /// Libera la entrada y las señales que consumen la posición y la llegada.
  void _remove() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    entry?.dispose();
    _bounds.dispose();
    _landing.dispose();
  }
}
