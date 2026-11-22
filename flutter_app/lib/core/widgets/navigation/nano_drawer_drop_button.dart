import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/nano_motion.dart';
import 'nano_drawer_layout.dart';
import 'nano_navigation_owl_face.dart';
import 'nano_owl_flight.dart';
import 'nano_owl_living_controller.dart';

part 'nano_drawer_drop_flight.part.dart';

/// Abre el drawer y conserva los gestos que lo cambian de lado o restauran la barra.
class NanoDrawerDropButton extends ConsumerStatefulWidget {
  const NanoDrawerDropButton({
    super.key,
    required this.onOpen,
    this.onRestoreBar,
    this.onSideChange,
    this.size = NanoDrawerLayout.buttonSize,
    this.tooltip = 'Abrir menú de navegación',
    this.role = NanoOwlAnchorRole.drawerAccess,
  });

  final VoidCallback onOpen;
  final VoidCallback? onRestoreBar;
  final ValueChanged<bool>? onSideChange;
  final double size;
  final String tooltip;
  final NanoOwlAnchorRole role;

  @override
  ConsumerState<NanoDrawerDropButton> createState() =>
      _NanoDrawerDropButtonState();
}

class _NanoDrawerDropButtonState extends ConsumerState<NanoDrawerDropButton> {
  static const double _triggerDy = 44;
  static const double _triggerDx = 48;
  final _faceKey = GlobalKey();
  NanoOwlFlight? _flight;
  bool _pressed = false;
  bool _thresholdReached = false;

  /// Retira el gesto todavía activo si una ventana o ruta reemplaza el control.
  @override
  void dispose() {
    _flight?.abandon();
    super.dispose();
  }

  /// Activa solo toques confirmados, también cuando llegan desde TalkBack.
  void _activate() {
    if (ref.read(nanoOwlFlightProvider).hidden.value) return;
    HapticFeedback.lightImpact();
    ref.read(nanoOwlLivingProvider.notifier).reportTapPress();
    widget.onOpen();
  }

  /// Mantiene el área táctil y la conversión accesible mientras registra el rostro.
  @override
  Widget build(BuildContext context) {
    final restore = widget.onRestoreBar;
    return Semantics(
      button: true,
      label: widget.tooltip,
      customSemanticsActions: restore == null
          ? null
          : {
              const CustomSemanticsAction(label: 'Convertir en barra inferior'):
                  restore,
            },
      child: Tooltip(
        message: widget.tooltip,
        child: Listener(
          // Intercepta la cancelación antes de que se interprete como una suelta.
          onPointerCancel: (_) => _cancelPan(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapDown: (_) => _setPressed(true),
            onTapCancel: () => _setPressed(false),
            onTap: () {
              _setPressed(false);
              _activate();
            },
            onPanStart: _startPan,
            onPanUpdate: _updatePan,
            onPanEnd: _endPan,
            onPanCancel: _cancelPan,
            child: SizedBox.square(
              dimension: widget.size,
              child: Center(
                child: NanoOwlFlightAnchor(
                  key: _faceKey,
                  role: widget.role,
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
      ),
    );
  }

  /// Separa la compresión de un toque de la animación que posee el overlay.
  void _setPressed(bool pressed) => setState(() => _pressed = pressed);
}
