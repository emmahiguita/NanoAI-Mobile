// nano_3d_flip_transition.dart — Transición limpia de apertura/cierre del panel de Búho AI.
// QUÉ HACE: Anima la aparición y contracción de [panelChild] a su ancho final sin
//           redimensionar desde 76 dp (evita overflows transitorios en cabecera/compositor).
// CÓMO FUNCIONA: Usa AnimatedSwitcher ligero (180 ms entrada / 140 ms salida) con
//                FadeTransition + ScaleTransition desde topCenter y altura acotada.
// POR QUÉ EXISTE: Reemplaza el morphing de ancho + giro 3D pesado que causaba lag,
//                 reflows y zona muerta bloqueante bajo el panel.
library;

import 'package:flutter/material.dart';
import 'nano_animation_policy.dart';

/// Envuelve el panel de Búho AI con transición suave de escala + opacidad y altura máxima.
class NanoAssistantPanelTransition extends StatefulWidget {
  const NanoAssistantPanelTransition({
    super.key,
    required this.expanded,
    required this.maxHeight,
    required this.panelChild,
  });

  final bool expanded;
  final double maxHeight;
  final Widget panelChild;

  @override
  State<NanoAssistantPanelTransition> createState() =>
      _NanoAssistantPanelTransitionState();
}

class _NanoAssistantPanelTransitionState
    extends State<NanoAssistantPanelTransition>
    with NanoAnimationPolicy {
  @override
  void onMotionPolicyChanged() {}

  @override
  Widget build(BuildContext context) {
    final reduce = !motionEnabled;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 180),
      reverseDuration: reduce ? Duration.zero : const Duration(milliseconds: 140),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => reduce
          ? child
          : FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.93, end: 1.0).animate(animation),
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
      child: widget.expanded
          ? ConstrainedBox(
              key: const ValueKey<bool>(true),
              constraints: BoxConstraints(maxHeight: widget.maxHeight),
              child: widget.panelChild,
            )
          : const SizedBox.shrink(key: ValueKey<bool>(false)),
    );
  }
}
