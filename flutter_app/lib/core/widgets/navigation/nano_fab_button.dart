import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../theme/nano_motion.dart';
import 'nano_liquid_playground.dart';
import 'nano_navigation_owl_face.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_owl_flight.dart';
import 'nano_owl_living_controller.dart';

part 'nano_fab_button_flight.part.dart';

/// Acceso universal al menú Nano en la barra inferior con el rostro del búho.
/// Al tocar abre o cierra el menú de opciones FAB; al arrastrar hacia arriba (hacia
/// el lado izquierdo o derecho) desplaza el búho con el dedo, vuela al borde superior
/// correspondiente y convierte la barra de navegación en el modo Drawer.
class NanoFabButton extends ConsumerStatefulWidget {
  const NanoFabButton({
    super.key,
    this.size = 46,
    required this.brightness,
    this.selectedTabIndex = -1,
  });
  final double size;
  final Brightness brightness;
  final int selectedTabIndex;

  @override
  ConsumerState<NanoFabButton> createState() => _NanoFabButtonState();
}

class _NanoFabButtonState extends ConsumerState<NanoFabButton> {
  static const double _triggerUpDy = -44.0;
  static const double _triggerSideDx = 48.0;

  final _faceKey = GlobalKey();
  NanoOwlFlight? _flight;
  bool _pressed = false;
  bool _thresholdReached = false;

  /// Libera el gesto si se desmonta el botón antes de que el usuario suelte.
  @override
  void dispose() {
    _flight?.abandon();
    super.dispose();
  }

  /// Reserva las actualizaciones del estado del botón para este widget.
  void _updateState(VoidCallback fn) => setState(fn);

  /// Una sola activación abre o cierra el menú contextual del FAB.
  void _activate() {
    if (ref.read(nanoOwlFlightProvider).hidden.value) return;
    HapticFeedback.lightImpact();
    ref.read(nanoOwlLivingProvider.notifier).reportTapPress();
    ref.read(nanoNavModeProvider.notifier).toggleFabMenu();
  }

  /// Mantiene el acceso al menú y registra el rostro que recibe el aterrizaje.
  @override
  Widget build(BuildContext context) {
    final open = ref.watch(
      nanoNavModeProvider.select((state) => state.isFabMenuOpen),
    );
    final reduced = NanoMotion.reduceMotion(context);
    final duration = NanoMotion.adapt(context, NanoMotionDurations.press);
    final label = open ? 'Cerrar opciones de Nano' : 'Abrir opciones de Nano';

    return Semantics(
      button: true,
      label: label,
      expanded: open,
      onTap: _activate,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Listener(
          // Flutter puede entregar onPanEnd al cancelar un arrastre ya aceptado.
          onPointerCancel: (_) => _cancelPan(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: () {
              setState(() => _pressed = false);
              _activate();
            },
            onLongPress: () {
              if (ref.read(nanoOwlFlightProvider).hidden.value) return;
              HapticFeedback.mediumImpact();
              // En producción abre el Búho Flotante; el playground queda solo para debug.
              if (kDebugMode) {
                NanoLiquidPlayground.show(context);
              } else {
                NanoFloatingWrapper.expand();
              }
            },
            onPanStart: _startPan,
            onPanUpdate: _updatePan,
            onPanEnd: _endPan,
            onPanCancel: _cancelPan,
            child: SizedBox.square(
              dimension: widget.size,
              child: Center(
                child: AnimatedScale(
                  scale: reduced ? 1 : (_pressed ? .93 : 1),
                  duration: duration,
                  curve: NanoMotionCurves.press,
                  child: NanoOwlFlightAnchor(
                    key: _faceKey,
                    role: NanoOwlAnchorRole.dock,
                    child: NanoNavigationOwlFace(
                      size: widget.size,
                      brightness: widget.brightness,
                      active: open,
                      pressed: _pressed,
                      selectedTabIndex: widget.selectedTabIndex,
                    ),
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
