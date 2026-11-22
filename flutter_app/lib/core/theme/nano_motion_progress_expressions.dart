// nano_motion_progress_expressions.dart — Expresiones de carga y scroll del catálogo Nano Motion.
// QUÉ HACE: Provee progreso accesible (progress-state) y progreso de desplazamiento aislado (scroll-progress).
// CÓMO FUNCIONA: Respeta MediaQuery.disableAnimationsOf y aísla repintados con RepaintBoundary y ValueNotifier.
// POR QUÉ: Mantiene 60fps en scroll y evita bucles de carga continuos bajo movimiento reducido.
library;

import 'package:flutter/material.dart';
import 'nano_motion.dart';

/// QUÉ: indicador de progreso lineal accesible (`progress-state`) con soporte real de movimiento reducido.
/// CÓMO: usa Semantics y LinearProgressIndicator; si `value == null` bajo reduced motion, muestra pista estática.
/// POR QUÉ: representa carga, progreso medible y estado sin animaciones continuas no deseadas.
class NanoProgressStateBar extends StatelessWidget {
  const NanoProgressStateBar({
    super.key,
    required this.label,
    this.value,
    this.minHeight = 4,
    this.color,
    this.backgroundColor,
    this.showPercentage = false,
  });

  final String label;
  final double? value;
  final double minHeight;
  final Color? color;
  final Color? backgroundColor;
  final bool showPercentage;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colors = Theme.of(context).colorScheme;
    final normalized = value?.clamp(0.0, 1.0);
    final activeColor = color ?? colors.primary;
    final trackColor = backgroundColor ?? colors.surfaceContainerHighest;
    final effectiveValue = normalized ?? (reduced ? 1.0 : null);
    final effectiveColor = normalized == null && reduced
        ? activeColor.withValues(alpha: 0.45)
        : activeColor;

    return Semantics(
      label: label,
      value: normalized == null ? null : '${(normalized * 100).round()} por ciento',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showPercentage && normalized != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                Text(
                  '${(normalized * 100).round()}%',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 5),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(minHeight),
            child: LinearProgressIndicator(
              value: effectiveValue,
              minHeight: minHeight,
              color: effectiveColor,
              backgroundColor: trackColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// QUÉ: barra delgada de progreso de scroll (`scroll-progress`) aislada en su propio RepaintBoundary.
/// CÓMO: escucha NotificationListener<ScrollNotification> sin recrear ScrollController ni redibujar la pantalla.
/// POR QUÉ: mantiene el scroll fluido y actualiza solo el indicador mediante ValueNotifier<double>.
class NanoScrollProgressBar extends StatefulWidget {
  const NanoScrollProgressBar({
    super.key,
    required this.child,
    this.height = 2.5,
    this.color,
  });

  final Widget child;
  final double height;
  final Color? color;

  @override
  State<NanoScrollProgressBar> createState() => _NanoScrollProgressBarState();
}

class _NanoScrollProgressBarState extends State<NanoScrollProgressBar> {
  final ValueNotifier<double> _progress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;
    final maxExtent = metrics.maxScrollExtent;
    final next = maxExtent <= 0
        ? 0.0
        : (metrics.pixels / maxExtent).clamp(0.0, 1.0);
    if ((next - _progress.value).abs() > 0.004) {
      _progress.value = next;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final accent = widget.color ?? Theme.of(context).colorScheme.primary;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: ValueListenableBuilder<double>(
                  valueListenable: _progress,
                  builder: (context, value, _) {
                    if (value <= 0.005) return SizedBox(height: widget.height);
                    return AnimatedOpacity(
                      opacity: 1.0,
                      duration: reduced
                          ? Duration.zero
                          : NanoMotionDurations.instant,
                      child: SizedBox(
                        height: widget.height,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: value,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(widget.height),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
