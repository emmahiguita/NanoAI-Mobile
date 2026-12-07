// automation_glass_360.dart — Efecto Glassmorphism 360° con halo perimetral rotativo.
// QUÉ HACE: Proyecta un haz de luz envolvente continuo de 360° con desenfoque de cristal líquido.
// CÓMO FUNCIONA: Usa SweepGradient animado (0..2π) + CustomPainter aislado con RepaintBoundary.
// POR QUÉ: Eleva la jerarquía visual de la Hero Card a Material 3 Expressive sin fugas de GPU (< 200 líneas).
library;

import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';

/// Contenedor de cristal líquido con borde de luz giratorio continuo en 360 grados.
class AutomationGlass360 extends StatefulWidget {
  const AutomationGlass360({
    super.key,
    required this.child,
    this.borderRadius = 28.0,
    this.accentColor = const Color(0xFF1D6FE8),
    this.isActionable = false,
  });

  final Widget child;
  final double borderRadius;
  final Color accentColor;
  final bool isActionable;

  @override
  State<AutomationGlass360> createState() => _AutomationGlass360State();
}

class _AutomationGlass360State extends State<AutomationGlass360>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _rotation;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _rotation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    if (!mounted) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_foreground && !reduceMotion) {
      if (!_rotation.isAnimating) _rotation.repeat();
    } else {
      if (_rotation.isAnimating) _rotation.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. Capa de borde lumínico rotativo 360°
          Positioned.fill(
            child: reduceMotion
                ? Container(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: widget.accentColor.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                  )
                : AnimatedBuilder(
                    animation: _rotation,
                    builder: (context, _) => CustomPaint(
                      painter: _GlassBorder360Painter(
                        phase: _rotation.value,
                        accent: widget.accentColor,
                        borderRadius: widget.borderRadius,
                        isActionable: widget.isActionable,
                      ),
                    ),
                  ),
          ),

          // 2. Cristal templado interior; omite BackdropFilter en gama baja para mantener 60 FPS.
          ClipRRect(
            borderRadius: radius,
            child: NanoDevicePerformanceTier.instance.allowGlassBackdropBlur
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: widget.child,
                  )
                : widget.child,
          ),
        ],
      ),
    );
  }
}

class _GlassBorder360Painter extends CustomPainter {
  const _GlassBorder360Painter({
    required this.phase,
    required this.accent,
    required this.borderRadius,
    required this.isActionable,
  });

  final double phase;
  final Color accent;
  final double borderRadius;
  final bool isActionable;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    final angle = phase * 2 * math.pi;

    // Borde neutro sutil sin gradientes cian/púrpura fluorescentes.
    final sweep = SweepGradient(
      center: Alignment.center,
      startAngle: 0.0,
      endAngle: math.pi * 2,
      transform: GradientRotation(angle),
      colors: [
        Colors.white.withValues(alpha: isActionable ? 0.28 : 0.16),
        Colors.white.withValues(alpha: 0.06),
        Colors.white.withValues(alpha: isActionable ? 0.22 : 0.12),
        Colors.white.withValues(alpha: 0.06),
        Colors.white.withValues(alpha: isActionable ? 0.28 : 0.16),
      ],
      stops: const [0.0, 0.25, 0.55, 0.85, 1.0],
    );

    final borderPaint = Paint()
      ..shader = sweep.createShader(rect)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _GlassBorder360Painter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.accent != accent ||
        oldDelegate.isActionable != isActionable;
  }
}
