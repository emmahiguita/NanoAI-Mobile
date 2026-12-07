part of 'nano_glass_window.dart';

/// Transición modal Glass con ciclo de vida seguro para [CurvedAnimation].
///
/// QUÉ HACE: Anima escala, traslación vertical y opacidad al abrir/cerrar `showNanoGlassWindow`.
/// CÓMO FUNCIONA: Crea y libera su [CurvedAnimation] en `initState` / `didUpdateWidget` / `dispose`.
/// POR QUÉ: Corrige la fuga de listeners al instanciar `CurvedAnimation` dentro de `transitionBuilder`.
class _NanoGlassWindowTransition extends StatefulWidget {
  const _NanoGlassWindowTransition({
    required this.animation,
    required this.reduced,
    required this.child,
  });

  final Animation<double> animation;
  final bool reduced;
  final Widget child;

  @override
  State<_NanoGlassWindowTransition> createState() =>
      _NanoGlassWindowTransitionState();
}

class _NanoGlassWindowTransitionState
    extends State<_NanoGlassWindowTransition> {
  late CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _curved = _createCurve(widget.animation);
  }

  @override
  void didUpdateWidget(covariant _NanoGlassWindowTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curved.dispose();
      _curved = _createCurve(widget.animation);
    }
  }

  CurvedAnimation _createCurve(Animation<double> parent) => CurvedAnimation(
    parent: parent,
    curve: NanoMotionCurves.glassSpring,
    reverseCurve: NanoMotionCurves.standardAccel,
  );

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reduced) {
      return FadeTransition(opacity: widget.animation, child: widget.child);
    }
    return AnimatedBuilder(
      animation: _curved,
      child: widget.child,
      builder: (context, content) {
        final t = _curved.value;
        final opacity = widget.animation.value.clamp(0.0, 1.0);
        final scale = lerpDouble(0.94, 1.0, t)!;
        final dy = lerpDouble(10.0, 0.0, t)!;
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(scale: scale, child: content),
          ),
        );
      },
    );
  }
}

/// Botón de cierre compacto superpuesto sin agregar franja superior desperdiciada.
///
/// QUÉ HACE: Expone un cierre accesible de 28×28 en la esquina superior derecha
///           de cualquier ventana `NanoWindowChrome.managed` sin añadir 40 px vacíos arriba.
/// POR QUÉ EXISTE: Unifica el borde superior profesional en todos los modales de Nano Mobile.
class _ManagedGlassCloseButton extends StatelessWidget {
  const _ManagedGlassCloseButton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 28,
      height: 28,
      child: Semantics(
        label: 'Cerrar ventana',
        button: true,
        child: IconButton(
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            CupertinoIcons.xmark_circle_fill,
            size: 20,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.68),
          ),
        ),
      ),
    );
  }
}
