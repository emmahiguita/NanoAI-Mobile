// nano_motion_expressions.dart — Expresiones reutilizables del catálogo nano-motion.
// QUÉ HACE: Centraliza icon-state (NanoStateFadeIcon) y press-scale (NanoPressScale).
// POR QUÉ: Reutiliza NanoMotionDurations, NanoMotionCurves y NanoPressResponse respetando
//   MediaQuery.disableAnimationsOf(context) y accesibilidad.
library;

import 'package:flutter/material.dart';
import 'nano_motion.dart';

/// Transición limpia entre iconos por estado real (`icon-state`), excluyendo
/// el icono saliente de lectores de pantalla durante el solapamiento.
class NanoStateFadeIcon extends StatelessWidget {
  const NanoStateFadeIcon({
    super.key,
    required this.stateId,
    required this.icon,
    this.size,
    this.color,
  });

  final Object stateId;
  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final child = Icon(icon, key: ValueKey(stateId), size: size, color: color);
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return AnimatedSwitcher(
      duration: NanoMotionDurations.quick,
      switchInCurve: NanoMotionCurves.standardDecel,
      switchOutCurve: NanoMotionCurves.standardAccel,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.center,
        children: [
          for (final outgoing in previous) ExcludeSemantics(child: outgoing),
          if (current != null) current,
        ],
      ),
      child: child,
    );
  }
}

/// Respuesta táctil `press-scale` que escala solo el contenido sin encoger el InkWell.
class NanoPressScale extends StatefulWidget {
  const NanoPressScale({
    super.key,
    required this.onPressed,
    required this.child,
    this.borderRadius,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final BorderRadius? borderRadius;

  @override
  State<NanoPressScale> createState() => _NanoPressScaleState();
}

class _NanoPressScaleState extends State<NanoPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scales = !reduced && widget.onPressed != null && _pressed;
    return InkWell(
      borderRadius: widget.borderRadius,
      onTap: widget.onPressed,
      onHighlightChanged: (v) => setState(() => _pressed = v),
      child: AnimatedScale(
        scale: scales ? NanoPressResponse.scaleDown : 1.0,
        duration: reduced ? Duration.zero : NanoMotionDurations.press,
        curve: NanoMotionCurves.press,
        child: widget.child,
      ),
    );
  }
}

/// QUÉ: transiciona de forma suave entre estados reales de una fila o sección de lista (`list-state`).
/// CÓMO: usa AnimatedSwitcher con ValueKey(stateKey) y respeta disableAnimationsOf sin desplazar el layout.
/// POR QUÉ: evita saltos visuales cuando cambia el estado (cargando, activo, descargando, vacío o error).
class NanoListStateFade extends StatelessWidget {
  const NanoListStateFade({
    super.key,
    required this.stateKey,
    required this.child,
    this.alignment = Alignment.centerLeft,
  });

  final Object stateKey;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : NanoMotionDurations.quick,
      switchInCurve: NanoMotionCurves.standardDecel,
      switchOutCurve: NanoMotionCurves.standardAccel,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: [
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      child: KeyedSubtree(key: ValueKey(stateKey), child: child),
    );
  }
}

/// QUÉ: realza el borde y tinte de un campo de formulario al recibir foco (`field-focus`).
/// CÓMO: escucha Focus(skipTraversal: true) sin desmontar ni mover el editor, FocusNode o teclado.
/// POR QUÉ: da feedback visual nítido en formularios conservando intacta la conexión IME.
class NanoFieldFocusFrame extends StatefulWidget {
  const NanoFieldFocusFrame({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  @override
  State<NanoFieldFocusFrame> createState() => _NanoFieldFocusFrameState();
}

class _NanoFieldFocusFrameState extends State<NanoFieldFocusFrame> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : NanoMotionDurations.quick,
        curve: NanoMotionCurves.standardDecel,
        padding: widget.padding,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          color: _focused
              ? scheme.primary.withValues(alpha: 0.04)
              : Colors.transparent,
          border: Border.all(
            color: _focused
                ? scheme.primary.withValues(alpha: 0.55)
                : Colors.transparent,
            width: _focused ? 1.25 : 1.0,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
