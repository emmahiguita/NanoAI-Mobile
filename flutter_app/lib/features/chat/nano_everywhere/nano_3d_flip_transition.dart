// nano_3d_flip_transition.dart — Transición limpia y rápida entre el orbe y el panel de Búho AI.
// QUÉ HACE: Alterna entre [orbChild] y [panelChild] sin giro 3D pesado ni destello blanco.
// CÓMO FUNCIONA: Usa AnimatedSwitcher ligero (150 ms) respetando reducción de movimiento.
// POR QUÉ: Elimina la animación 3D de 480 ms que introducía lag y distracción al abrir Búho AI.
library;

import 'package:flutter/material.dart';
import 'nano_animation_policy.dart';

class Nano3dFlipTransition extends StatefulWidget {
  const Nano3dFlipTransition({
    super.key,
    required this.expanded,
    required this.orbChild,
    required this.panelChild,
    this.duration = const Duration(milliseconds: 150),
  });

  final bool expanded;
  final Widget orbChild;
  final Widget panelChild;
  final Duration duration;

  @override
  State<Nano3dFlipTransition> createState() => _Nano3dFlipTransitionState();
}

class _Nano3dFlipTransitionState extends State<Nano3dFlipTransition>
    with NanoAnimationPolicy {
  @override
  void onMotionPolicyChanged() {}

  /// Muestra de forma inmediata y limpia el orbe o el panel sin perspectiva 3D.
  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(
      key: ValueKey<bool>(widget.expanded),
      child: widget.expanded ? widget.panelChild : widget.orbChild,
    );
    // Mantiene siempre AnimatedSwitcher en el árbol (con Duration.zero si no hay
    // movimiento) para nunca desmontar NanoAssistantPanel cuando un popover pausa TickerMode.
    return AnimatedSwitcher(
      duration: motionEnabled ? widget.duration : Duration.zero,
      reverseDuration: motionEnabled ? widget.duration : Duration.zero,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: widget.expanded ? Alignment.topCenter : Alignment.center,
        children: [
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      transitionBuilder: (current, animation) => motionEnabled
          ? FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.95, end: 1.0).animate(animation),
                child: current,
              ),
            )
          : current,
      child: child,
    );
  }
}
