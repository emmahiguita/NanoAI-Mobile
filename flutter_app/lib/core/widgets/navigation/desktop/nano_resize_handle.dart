// nano_resize_handle.dart — Tirador visual universal para redimensionar paneles por arrastre (< 85 líneas).
// QUÉ HACE: Provee una barra interactiva (vertical u horizontal) con cápsula central visible,
//   resaltado al pasar el cursor, arrastre fluido y doble clic para igualar proporciones.
// CÓMO FUNCIONA: Combina `MouseRegion` (`resizeColumn`/`resizeRow`) y `GestureDetector` con
//   área táctil de 14px para facilitar el agarre en ventanas y cuadrículas multi-panel.
// POR QUÉ EXISTE: Reutiliza un solo control ergonómico en Workspace PC y Navegador (DRY/SRP).
library;

import 'package:flutter/material.dart';

class NanoResizeHandle extends StatefulWidget {
  const NanoResizeHandle({
    super.key,
    required this.axis,
    required this.onDelta,
    this.onReset,
    this.thickness = 14,
  });

  /// `Axis.horizontal` = divisor vertical entre columnas; `Axis.vertical` = divisor horizontal entre filas.
  final Axis axis;
  final ValueChanged<double> onDelta;
  final VoidCallback? onReset;
  final double thickness;

  @override
  State<NanoResizeHandle> createState() => _NanoResizeHandleState();
}

class _NanoResizeHandleState extends State<NanoResizeHandle> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCol = widget.axis == Axis.horizontal;
    final active = _hovered || _dragging;
    final lineColor = active
        ? scheme.primary.withValues(alpha: 0.72)
        : scheme.outlineVariant.withValues(alpha: 0.42);
    final pillColor = active
        ? scheme.primary
        : scheme.onSurfaceVariant.withValues(alpha: 0.48);

    return MouseRegion(
      cursor: isCol
          ? SystemMouseCursors.resizeColumn
          : SystemMouseCursors.resizeRow,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: 'Arrastra para redimensionar · Doble clic para centrar',
        waitDuration: const Duration(milliseconds: 650),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: widget.onReset,
          onHorizontalDragStart: isCol ? (_) => setState(() => _dragging = true) : null,
          onHorizontalDragUpdate: isCol ? (d) => widget.onDelta(d.delta.dx) : null,
          onHorizontalDragEnd: isCol ? (_) => setState(() => _dragging = false) : null,
          onHorizontalDragCancel: isCol ? () => setState(() => _dragging = false) : null,
          onVerticalDragStart: !isCol ? (_) => setState(() => _dragging = true) : null,
          onVerticalDragUpdate: !isCol ? (d) => widget.onDelta(d.delta.dy) : null,
          onVerticalDragEnd: !isCol ? (_) => setState(() => _dragging = false) : null,
          onVerticalDragCancel: !isCol ? () => setState(() => _dragging = false) : null,
          child: SizedBox(
            width: isCol ? widget.thickness : double.infinity,
            height: isCol ? double.infinity : widget.thickness,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: isCol ? (active ? 2.0 : 1.0) : double.infinity,
                  height: isCol ? double.infinity : (active ? 2.0 : 1.0),
                  color: lineColor,
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: isCol ? (active ? 5 : 3.5) : (active ? 42 : 30),
                  height: isCol ? (active ? 42 : 30) : (active ? 5 : 3.5),
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
