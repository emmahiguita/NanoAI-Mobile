import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

part 'nano_nav_bar_elastic_scope.part.dart';

/// Carcasa física elástica Liquid Glass para la barra de navegación.
///
/// Qué hace: observa pasivamente los toques y arrastres sobre la cápsula
/// (sin robar gestos a pestañas, búsqueda ni FAB) para expandir, estirar y
/// comprimir toda la barra con conservación de volumen líquido y rebote
/// elástico [SpringSimulation] al soltar.
/// Cómo funciona: un [Listener] registra desplazamiento relativo del dedo y
/// dispara simulaciones de resorte subamortiguado en X/Y; respeta
/// `MediaQuery.disableAnimationsOf`.
class NanoNavBarElasticShell extends StatefulWidget {
  const NanoNavBarElasticShell({
    super.key,
    required this.child,
    this.activeEnergy = false,
  });

  final Widget child;
  final bool activeEnergy;

  @override
  State<NanoNavBarElasticShell> createState() => _NanoNavBarElasticShellState();
}

class _NanoNavBarElasticShellState extends State<NanoNavBarElasticShell>
    with TickerProviderStateMixin {
  static const _spring = SpringDescription(
    mass: 0.8,
    stiffness: 420.0,
    damping: 32.0,
  );

  late final AnimationController _sx = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );
  late final AnimationController _sy = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );
  late final AnimationController _tx = AnimationController.unbounded(
    vsync: this,
    value: 0.0,
  );
  late final AnimationController _ty = AnimationController.unbounded(
    vsync: this,
    value: 0.0,
  );

  final _elastic = ValueNotifier(const NanoBarElasticState());
  Offset? _downPos;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _snapRest();
  }

  void _snapRest() {
    _sx.value = 1.0;
    _sy.value = 1.0;
    _tx.value = 0.0;
    _ty.value = 0.0;
  }

  void _springTo(AnimationController ctrl, double target) {
    ctrl.animateWith(
      SpringSimulation(
        _spring,
        ctrl.value,
        target,
        ctrl.velocity.clamp(-8.0, 8.0),
      ),
    );
  }

  Offset _localUv(Offset local) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      return const Offset(0.5, 0.5);
    }
    return Offset(
      (local.dx / box.size.width).clamp(0.0, 1.0),
      (local.dy / box.size.height).clamp(0.0, 1.0),
    );
  }

  void _onPointerDown(PointerDownEvent e) {
    if (_reduced) return;
    _downPos = e.position;
    _elastic.value = NanoBarElasticState(
      touchUv: _localUv(e.localPosition),
      deform: 0.45,
    );
    // Expansión líquida inmediata al apoyar el dedo sobre el cristal.
    _springTo(_sx, 1.008);
    _springTo(_sy, 1.012);
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (_reduced || _downPos == null) return;
    final delta = e.position - _downPos!;
    // Curva suave para estirar progresivamente sin romper el layout.
    final nx = (delta.dx / 85.0).clamp(-1.0, 1.0);
    final ny = (delta.dy / 68.0).clamp(-1.0, 1.0);
    final ax = nx.abs();
    final ay = ny.abs();
    _elastic.value = NanoBarElasticState(
      touchUv: _localUv(e.localPosition),
      deform: (0.45 + math.max(ax, ay) * 0.55).clamp(0.0, 1.0),
    );

    // Conservación de volumen: estirar en X comprime en Y y viceversa.
    final targetSx = (1.008 + ax * 0.025 - ay * 0.014).clamp(0.98, 1.04);
    final targetSy = (1.012 + ay * 0.030 - ax * 0.016).clamp(0.98, 1.045);
    final targetTx = nx * 2.0;
    final targetTy = ny * 1.5;

    _sx.value = _sx.value + (targetSx - _sx.value) * 0.42;
    _sy.value = _sy.value + (targetSy - _sy.value) * 0.42;
    _tx.value = _tx.value + (targetTx - _tx.value) * 0.42;
    _ty.value = _ty.value + (targetTy - _ty.value) * 0.42;
  }

  void _onPointerEnd() {
    _downPos = null;
    if (_reduced) return;
    _elastic.value = NanoBarElasticState(
      touchUv: _elastic.value.touchUv,
      deform: 0.0,
    );
    _springTo(_sx, 1.0);
    _springTo(_sy, 1.0);
    _springTo(_tx, 0.0);
    _springTo(_ty, 0.0);
  }

  @override
  void dispose() {
    _elastic.dispose();
    _sx.dispose();
    _sy.dispose();
    _tx.dispose();
    _ty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced) return widget.child;
    return NanoBarElasticScope(
      notifier: _elastic,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: (_) => _onPointerEnd(),
        onPointerCancel: (_) => _onPointerEnd(),
        child: AnimatedBuilder(
          animation: Listenable.merge([_sx, _sy, _tx, _ty]),
          child: widget.child,
          builder: (context, child) {
            final sx = _sx.value.clamp(0.90, 1.15);
            final sy = _sy.value.clamp(0.90, 1.18);
            final skewX = (_tx.value / 180.0).clamp(-0.045, 0.045);
            final matrix = Matrix4.identity()
              ..translateByDouble(_tx.value, _ty.value, 0.0, 1.0)
              ..scaleByDouble(sx, sy, 1.0, 1.0)
              ..setEntry(0, 1, skewX * math.min(1.0, sy));
            return Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: child,
            );
          },
        ),
      ),
    );
  }
}
