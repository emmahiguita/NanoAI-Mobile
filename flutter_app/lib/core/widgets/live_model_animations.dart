// live_model_animations.dart — Microinteracciones y animaciones activas de tarjetas/modelos.
// QUÉ HACE: Agrupa FloatingModelIcon, AnimatedActiveBorder y PressableScale.
// CÓMO FUNCIONA: Respeta MediaQuery.disableAnimationsOf, pausa tickers en reduceMotion
//                y usa tokens de NanoMotionDurations / NanoMotionCurves.
// POR QUÉ: Mantiene la separación de responsabilidades por debajo de 200 líneas.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import '../theme/nano_motion.dart';

/// Flotación vertical mínima (±2px) para el icono del modelo activo.
class FloatingModelIcon extends StatefulWidget {
  const FloatingModelIcon({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<FloatingModelIcon> createState() => _FloatingModelIconState();
}

class _FloatingModelIconState extends State<FloatingModelIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _movement;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _movement = Tween<double>(
      begin: -2,
      end: 2,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncController();
  }

  @override
  void didUpdateWidget(covariant FloatingModelIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _syncController();
  }

  void _syncController() {
    final shouldRun = widget.active && !_reduceMotion && TickerMode.of(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || _reduceMotion) return widget.child;

    return AnimatedBuilder(
      animation: _movement,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, _movement.value),
        child: child,
      ),
      child: widget.child,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// Borde degradado giratorio + resplandor respirando para la tarjeta activa.
class AnimatedActiveBorder extends StatefulWidget {
  const AnimatedActiveBorder({
    super.key,
    required this.active,
    required this.child,
    this.borderRadius = 19,
  });

  final bool active;
  final Widget child;
  final double borderRadius;

  @override
  State<AnimatedActiveBorder> createState() => _AnimatedActiveBorderState();
}

class _AnimatedActiveBorderState extends State<AnimatedActiveBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncController();
  }

  @override
  void didUpdateWidget(covariant AnimatedActiveBorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _syncController();
  }

  void _syncController() {
    final shouldRun = widget.active && !_reduceMotion && TickerMode.of(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    if (!widget.active || _reduceMotion) return widget.child;

    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final breath = 0.5 + 0.5 * math.sin(_controller.value * 2 * math.pi);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: SweepGradient(
              transform: GradientRotation(_controller.value * 2 * math.pi),
              colors: [
                colors.success,
                colors.accent.withValues(alpha: 0.2),
                colors.accent,
                colors.success.withValues(alpha: 0.2),
                colors.success,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: colors.success.withValues(alpha: 0.10 + breath * 0.14),
                blurRadius: 22,
              ),
            ],
          ),
          padding: const EdgeInsets.all(1.2),
          child: child,
        );
      },
      child: widget.child,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// Respuesta táctil de botones: presión 1.0 → [pressedScale] sin competir con gestos.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: NanoMotionDurations.instant,
        curve: NanoMotionCurves.press,
        child: widget.child,
      ),
    );
  }
}
