part of 'nano_universal_drawer_overlay.dart';

/// Anima el panel dentro de su espacio reservado (izquierdo o derecho), incluso al cerrar.
class _NanoDrawerMotion extends StatefulWidget {
  const _NanoDrawerMotion({required this.builder, this.onRight = false});

  final Widget Function(
    void Function(VoidCallback) dismiss,
    Widget Function(Widget) slide,
  )
  builder;
  final bool onRight;

  /// Mantiene el reloj de animación durante la apertura y el cierre.
  @override
  State<_NanoDrawerMotion> createState() => _NanoDrawerMotionState();
}

class _NanoDrawerMotionState extends State<_NanoDrawerMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: NanoMotionDurations.navigation,
    reverseDuration: NanoMotionDurations.quick,
  );
  bool _closing = false;

  /// Hace instantánea la presentación si se desactivan las animaciones.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (!_closing) _motion.value = 1;
    } else if (!_closing && _motion.isDismissed) {
      _motion.forward();
    }
  }

  /// Libera el espacio solo después de retirar el panel. Si cambia la ruta,
  /// el desmontaje cancela la transición y descarta su callback.
  Future<void> dismiss(VoidCallback finish) async {
    if (_closing) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      finish();
      return;
    }
    setState(() => _closing = true);
    try {
      await _motion.reverse().orCancel;
      if (mounted) finish();
    } on TickerCanceled {
      // La ruta o el modo cambiaron antes de terminar.
    }
  }

  /// Cancela la animación y sus acciones pendientes al abandonar el panel.
  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  /// Entrega el cierre al panel y a la barrera sin recuperar estado por clave global.
  @override
  Widget build(BuildContext context) => widget.builder(dismiss, _slide);

  /// Recorta solo el panel durante el deslizamiento y mantiene fija la barrera.
  Widget _slide(Widget panel) => ClipRect(
    child: IgnorePointer(
      ignoring: _closing,
      child: AnimatedBuilder(
        animation: _motion,
        child: panel,
        builder: (context, child) {
          final progress = NanoMotionCurves.standardDecel.transform(
            _motion.value,
          );
          final dx = widget.onRight ? (1 - progress) : (progress - 1);
          return FractionalTranslation(
            translation: Offset(dx, 0),
            child: child,
          );
        },
      ),
    ),
  );
}
