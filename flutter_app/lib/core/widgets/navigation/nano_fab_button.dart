import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_navigation_owl_face.dart';
import 'nano_nav_mode_provider.dart';

part 'nano_fab_button_flight.part.dart';

/// Acceso universal al menú Nano en la barra inferior con el rostro del búho.
/// Al tocar abre o cierra el menú de opciones FAB; al arrastrar hacia arriba (hacia
/// el lado izquierdo o derecho) desplaza el búho con el dedo, vuela al borde superior
/// correspondiente y convierte la barra de navegación en el modo Drawer.
class NanoFabButton extends ConsumerStatefulWidget {
  const NanoFabButton({super.key, this.size = 46, required this.brightness});

  final double size;
  final Brightness brightness;

  @override
  ConsumerState<NanoFabButton> createState() => _NanoFabButtonState();
}

class _NanoFabButtonState extends ConsumerState<NanoFabButton>
    with SingleTickerProviderStateMixin {
  static const double _triggerUpDy = -44.0;
  static const double _triggerSideDx = 48.0;

  AnimationController? _flight;

  OverlayEntry? _flightEntry;
  Offset _originCenter = Offset.zero;
  Offset _dragDelta = Offset.zero;
  Offset _flightStart = Offset.zero;
  Offset _flightEnd = Offset.zero;
  bool _pressed = false;
  bool _dragging = false;
  bool _flying = false;
  bool _thresholdReached = false;

  /// Libera la animación si hubo vuelo. Un toque simple no crea un ticker
  /// cuando Flutter ya está desmontando el botón y su suscripción.
  @override
  void dispose() {
    _removeFlightOverlay();
    final flight = _flight;
    _flight = null;
    flight?.dispose();
    super.dispose();
  }

  /// Una sola activación abre o cierra el menú contextual del FAB.
  void _activate() {
    HapticFeedback.lightImpact();
    ref.read(nanoNavModeProvider.notifier).toggleFabMenu();
  }

  /// Inicia el arrastre libre del búho desde el FAB hacia la parte superior/lateral.
  void _startPan(DragStartDetails details) {
    if (_flying) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _originCenter = box.localToGlobal(box.size.center(Offset.zero));
    _dragDelta = Offset.zero;
    _dragging = true;
    _pressed = true;
    _thresholdReached = false;
    _insertFlightOverlay();
    setState(() {});
  }

  /// Actualiza la posición del búho en pantalla y notifica al cruzar el umbral.
  void _updatePan(DragUpdateDetails details) {
    if (!_dragging || _flying) return;
    _dragDelta += details.delta;
    final reached =
        _dragDelta.dy <= _triggerUpDy || _dragDelta.dx.abs() >= _triggerSideDx;
    if (reached && !_thresholdReached) {
      HapticFeedback.selectionClick();
    }
    _thresholdReached = reached;
    _flightEntry?.markNeedsBuild();
  }

  /// Al soltar, si se deslizó hacia arriba o lateralmente, vuela al borde superior
  /// izquierdo o derecho y convierte la barra en modo Drawer sin errores.
  void _endPan(DragEndDetails details) {
    if (!_dragging || _flying) return;
    final media = MediaQuery.of(context);
    final current = _originCenter + _dragDelta;
    final vy = details.velocity.pixelsPerSecond.dy;
    final vx = details.velocity.pixelsPerSecond.dx;
    final shouldConvert =
        _dragDelta.dy <= _triggerUpDy ||
        vy < -200 ||
        current.dy < media.size.height * 0.65 ||
        (_dragDelta.dx.abs() >= _triggerSideDx && _dragDelta.dy <= 16);

    if (shouldConvert) {
      final onRight = vx.abs() > 240
          ? vx > 0
          : current.dx >= media.size.width * 0.56;
      HapticFeedback.mediumImpact();
      _flyTo(
        start: current,
        end: _calculateTopDestination(media.size, media, onRight: onRight),
        onDone: () {
          ref
              .read(nanoNavModeProvider.notifier)
              .convertToDrawer(onRight: onRight, openPanel: true);
        },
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

  @override
  Widget build(BuildContext context) {
    final open = ref.watch(
      nanoNavModeProvider.select((state) => state.isFabMenuOpen),
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final label = open ? 'Cerrar opciones de Nano' : 'Abrir opciones de Nano';
    final hidden = _dragging || _flying;

    return Semantics(
      button: true,
      label: label,
      expanded: open,
      onTap: _activate,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            setState(() => _pressed = false);
            _activate();
          },
          onPanStart: _startPan,
          onPanUpdate: _updatePan,
          onPanEnd: _endPan,
          onPanCancel: _resetDragState,
          child: SizedBox.square(
            dimension: math.max(48, widget.size),
            child: Opacity(
              opacity: hidden ? 0.0 : 1.0,
              child: Center(
                child: AnimatedScale(
                  scale: reduced ? 1 : (_pressed ? .95 : 1),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: NanoNavigationOwlFace(
                    size: widget.size,
                    brightness: widget.brightness,
                    active: open,
                    pressed: _pressed,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
