import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/nano_motion.dart';
import 'nano_dock_palette.dart';

part 'nano_dock_tab_lens.part.dart';

/// Anima una sola lente a través de una fila de destinos del mismo ancho.
class NanoDockTabStrip extends StatefulWidget {
  const NanoDockTabStrip({
    super.key,
    required this.selectedIndex,
    required this.count,
    required this.height,
    required this.brightness,
    required this.onSelect,
    required this.child,
    this.onDragProgress,
    this.onDragFinished,
  }) : assert(count > 0);

  final int selectedIndex, count;
  final double height;
  final Brightness brightness;
  final ValueChanged<int> onSelect;
  final Widget child;
  final ValueChanged<double>? onDragProgress;
  final VoidCallback? onDragFinished;

  @override
  State<NanoDockTabStrip> createState() => _NanoDockTabStripState();
}

class _NanoDockTabStripState extends State<NanoDockTabStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _position = AnimationController.unbounded(
    value: math.max(0, widget.selectedIndex).toDouble(),
    vsync: this,
  );
  bool _dragging = false;
  bool _reduced = false;

  /// Ajusta de inmediato la posición al activar Reducir movimiento.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (!_dragging && _reduced) _settle();
  }

  /// La selección del router es canónica, incluso al navegar con Atrás.
  @override
  void didUpdateWidget(covariant NanoDockTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.count != widget.count) {
      _dragging = false;
      _settle(_position.velocity);
    }
  }

  /// Vuelve al destino confirmado con el resorte de cristal de Nano.
  void _settle([double velocity = 0]) {
    final target = math.max(0, widget.selectedIndex).toDouble();
    if (_reduced || widget.selectedIndex < 0) {
      _position.value = target;
      return;
    }
    _position.animateWith(
      NanoSprings.createSimulation(
        start: _position.value,
        end: target,
        velocity: velocity.clamp(-8.0, 8.0).toDouble(),
      ),
    );
  }

  /// Mapea la posición del dedo en el carril, incluyendo la dirección RTL.
  double _tabAt(double dx, double width, bool rtl) {
    final slot = width / widget.count;
    final fromStart = rtl ? width - dx : dx;
    return (fromStart / slot - .5).clamp(0.0, widget.count - 1.0).toDouble();
  }

  /// El gesto mueve la lente, pero cambia de pantalla solo al soltar.
  void _finishDrag(double velocity) {
    if (!_dragging) return;
    final target = _position.value.round();
    setState(() => _dragging = false);
    widget.onDragFinished?.call();
    _settle(velocity);
    if (target != widget.selectedIndex) {
      HapticFeedback.selectionClick();
      widget.onSelect(target);
    }
  }

  /// Libera la simulación cuando el teclado o la navegación retiran la fila.
  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  /// El carril recibe arrastres horizontales y deja el resto de gestos al dock.
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width <= 0) return widget.child;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (details) {
            final initial = _tabAt(details.localPosition.dx, width, rtl);
            setState(() => _dragging = true);
            _position.value = initial;
            widget.onDragProgress?.call(
              initial / math.max(1, widget.count - 1),
            );
          },
          onHorizontalDragUpdate: (details) {
            if (_dragging) {
              final next = _tabAt(details.localPosition.dx, width, rtl);
              _position.value = next;
              widget.onDragProgress?.call(next / math.max(1, widget.count - 1));
            }
          },
          onHorizontalDragEnd: (details) => _finishDrag(
            (details.primaryVelocity ?? 0) /
                width *
                widget.count *
                (rtl ? -1 : 1),
          ),
          onHorizontalDragCancel: () {
            if (!_dragging) return;
            setState(() => _dragging = false);
            widget.onDragFinished?.call();
            _settle();
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.selectedIndex >= 0 || _dragging)
                _NanoDockTabLens(
                  position: _position,
                  width: width,
                  height: widget.height,
                  selectedIndex: widget.selectedIndex,
                  count: widget.count,
                  tracking: _dragging,
                  reduced: _reduced,
                  rtl: rtl,
                  brightness: widget.brightness,
                ),
              widget.child,
            ],
          ),
        );
      },
    );
  }
}
