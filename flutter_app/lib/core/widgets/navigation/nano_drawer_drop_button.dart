import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'nano_drawer_layout.dart';
import 'nano_nav_constants.dart';
import 'nano_navigation_owl_face.dart';

part 'nano_drawer_drop_flight.part.dart';

/// Botón interactivo con el rostro del búho que en modo Drawer abre/cierra el panel
/// al pulsar, cambia entre lado izquierdo y derecho al deslizarse horizontalmente, y al
/// arrastrarse hacia abajo vuela a la posición del FAB inferior convirtiéndose en barra.
class NanoDrawerDropButton extends StatefulWidget {
  const NanoDrawerDropButton({
    super.key,
    required this.onOpen,
    this.onRestoreBar,
    this.onSideChange,
    this.size = NanoDrawerLayout.buttonSize,
    this.tooltip = 'Abrir menú de navegación',
  });

  final VoidCallback onOpen;
  final VoidCallback? onRestoreBar;
  final ValueChanged<bool>? onSideChange;
  final double size;
  final String tooltip;

  @override
  State<NanoDrawerDropButton> createState() => _NanoDrawerDropButtonState();
}

class _NanoDrawerDropButtonState extends State<NanoDrawerDropButton>
    with SingleTickerProviderStateMixin {
  static const double _triggerDy = 44.0;
  static const double _triggerDx = 48.0;
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(() => _flightEntry?.markNeedsBuild());

  OverlayEntry? _flightEntry;
  Offset _originCenter = Offset.zero;
  Offset _dragDelta = Offset.zero;
  Offset _flightStart = Offset.zero;
  Offset _flightEnd = Offset.zero;
  Brightness _brightness = Brightness.dark;
  bool _pressed = false;
  bool _dragging = false;
  bool _flying = false;
  bool _thresholdReached = false;

  @override
  void dispose() {
    _removeFlightOverlay();
    _flight.dispose();
    super.dispose();
  }

  /// Captura las coordenadas iniciales y muestra el búho sobre el Overlay raíz.
  void _startPan(DragStartDetails details) {
    if (_flying) return;
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final surface = overlay?.context.findRenderObject();
    if (box == null || !box.hasSize || surface is! RenderBox) return;
    _originCenter = box.localToGlobal(
      box.size.center(Offset.zero),
      ancestor: surface,
    );
    _dragDelta = Offset.zero;
    _brightness = Theme.of(context).brightness;
    _dragging = true;
    _pressed = true;
    _thresholdReached = false;
    _insertFlightOverlay(overlay!);
    setState(() {});
  }

  /// Actualiza la posición del búho durante el arrastre y emite pulso háptico en el umbral.
  void _updatePan(DragUpdateDetails details) {
    if (!_dragging || _flying) return;
    _dragDelta += details.delta;
    final reached =
        _dragDelta.dy >= _triggerDy || _dragDelta.dx.abs() >= _triggerDx;
    if (reached && !_thresholdReached) {
      HapticFeedback.selectionClick();
    }
    _thresholdReached = reached;
    _flightEntry?.markNeedsBuild();
  }

  /// Decide al soltar usando la geometría del overlay, incluso si el drawer
  /// redujo el ancho de la página que aloja el botón.
  void _endPan(DragEndDetails details) {
    if (!_dragging || _flying) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    final media = MediaQuery.of(overlay.context);
    final current = _originCenter + _dragDelta;
    final vy = details.velocity.pixelsPerSecond.dy;
    final vx = details.velocity.pixelsPerSecond.dx;
    final restore = widget.onRestoreBar;
    final shouldConvertToBar =
        restore != null &&
        (_dragDelta.dy >= _triggerDy ||
            vy > 200 ||
            current.dy > media.size.height * 0.52);

    if (shouldConvertToBar) {
      HapticFeedback.mediumImpact();
      _flyTo(
        start: current,
        end: _calculateFabDestination(media.size, media),
        onDone: restore,
      );
      return;
    }

    final sideCallback = widget.onSideChange;
    final isHorizontalSwap =
        sideCallback != null &&
        (_dragDelta.dx.abs() >= _triggerDx || vx.abs() > 220);

    if (isHorizontalSwap) {
      final targetRight = vx.abs() > 220
          ? vx > 0
          : current.dx >= media.size.width / 2;
      HapticFeedback.selectionClick();
      _flyTo(
        start: current,
        end: _calculateTopSideDestination(
          media.size,
          media,
          onRight: targetRight,
          originY: _originCenter.dy,
        ),
        onDone: () => sideCallback(targetRight),
      );
      return;
    }

    _flyTo(start: current, end: _originCenter);
  }

  void _resetDragState() {
    _removeFlightOverlay();
    if (!mounted) return;
    setState(() {
      _dragging = false;
      _flying = false;
      _pressed = false;
      _thresholdReached = false;
      _dragDelta = Offset.zero;
    });
  }

  /// Ofrece la conversión a TalkBack y la suspende mientras el búho está en vuelo.
  @override
  Widget build(BuildContext context) {
    final hidden = _dragging || _flying;
    return Semantics(
      button: true,
      label: widget.tooltip,
      customSemanticsActions: hidden ? null : _restoreBarActions,
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            if (_flying) return;
            setState(() => _pressed = false);
            HapticFeedback.lightImpact();
            widget.onOpen();
          },
          onPanStart: _startPan,
          onPanUpdate: _updatePan,
          onPanEnd: _endPan,
          onPanCancel: _resetDragState,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Opacity(
              opacity: hidden ? 0.0 : 1.0,
              child: Center(
                child: NanoNavigationOwlFace(
                  size: widget.size - 2,
                  brightness: Theme.of(context).brightness,
                  pressed: _pressed,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
