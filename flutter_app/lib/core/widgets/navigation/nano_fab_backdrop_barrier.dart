// nano_fab_backdrop_barrier.dart — Barrera óptica canónica del menú FAB sin fugas GPU.
// QUÉ HACE: Dibuja el velo translúcido/desenfocado detrás del menú FAB y cierra al tocar fuera.
// CÓMO FUNCIONA: Anima opacidad del scrim y sigma de blur con un AnimationController propio,
// sin envolver BackdropFilter en Opacity (evita saveLayer completo por frame en GPU).
// POR QUÉ EXISTE: Elimina duplicación entre el shell y el dock autónomo y evita que el FAB se pegue.
library;

import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../performance/nano_device_performance_tier.dart';
import '../../theme/nano_motion.dart';

/// Barrera flotante reutilizable para el menú contextual del Nano FAB.
///
/// 1. Qué hace: Presenta y retira suavemente el velo de enfoque detrás del menú FAB.
/// 2. Para qué sirve: Unifica la barrera del shell principal y del dock autónomo en un
///    único componente canónico (DRY/SRP) sin provocar tirones de GPU al abrir o cerrar.
/// 3. Cómo funciona: Controla la transición con un [AnimationController] único; modula
///    directamente el alfa del velo y el sigma de [ImageFilter.blur] en lugar de aplicar
///    `Opacity` sobre `BackdropFilter`.
/// 4. Entradas y salidas: Recibe [isOpen] y el callback [onDismiss] al tocar fuera.
/// 5. Dependencias: [NanoDevicePerformanceTier], [NanoMotion], [NanoMotionDurations].
/// 6. Estado modificado: Solo su propio progreso de animación interno.
/// 7. Errores controlados: Libera el controlador en [dispose], respeta movimiento reducido
///    y retira la capa del árbol al completar el cierre para no interceptar gestos.
/// 8. Responsabilidad arquitectónica: Core/Presentation (overlay de barrera del FAB).
class NanoFabBackdropBarrier extends StatefulWidget {
  const NanoFabBackdropBarrier({
    super.key,
    required this.isOpen,
    required this.onDismiss,
  });

  final bool isOpen;
  final VoidCallback onDismiss;

  @override
  State<NanoFabBackdropBarrier> createState() => _NanoFabBackdropBarrierState();
}

class _NanoFabBackdropBarrierState extends State<NanoFabBackdropBarrier>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: NanoMotionDurations.emphasized,
      reverseDuration: NanoMotionDurations.quick,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: NanoMotionCurves.standardDecel,
      reverseCurve: NanoMotionCurves.standardAccel,
    );
    if (widget.isOpen) _controller.forward();
  }

  /// Sincroniza el progreso ante cambios de accesibilidad (movimiento reducido).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NanoMotion.reduceMotion(context)) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
    }
  }

  /// Dispara apertura o cierre suave cuando cambia [NanoFabBackdropBarrier.isOpen].
  @override
  void didUpdateWidget(covariant NanoFabBackdropBarrier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen == oldWidget.isOpen) return;
    if (NanoMotion.reduceMotion(context)) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
      return;
    }
    if (widget.isOpen) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  /// Libera la curva y el controlador para garantizar cero tickers huérfanos.
  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Construye el velo sin `Opacity` sobre `BackdropFilter` para mantener 60–120 FPS.
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allowBlur = NanoDevicePerformanceTier.instance.allowDockBackdropBlur;
    final maxAlpha = allowBlur
        ? (isDark ? 0.30 : 0.44)
        : (isDark ? 0.38 : 0.52);

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final t = _curve.value.clamp(0.0, 1.0);
        if (!widget.isOpen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        final scrim = ColoredBox(
          color: Colors.black.withValues(alpha: maxAlpha * t),
        );
        // Evita crear BackdropFilter con sigma ≈ 0 y evita Opacity sobre BackdropFilter.
        final surface = allowBlur && t > 0.04
            ? ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5.5 * t, sigmaY: 5.5 * t),
                  child: scrim,
                ),
              )
            : scrim;
        return IgnorePointer(
          ignoring: !widget.isOpen,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDismiss,
            child: surface,
          ),
        );
      },
    );
  }
}
