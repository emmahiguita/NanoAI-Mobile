import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

part 'liquid_fluid_painter.part.dart';

/// Fondo de aurora líquida renderizado en CustomPaint dentro de RepaintBoundary.
/// Pausa el ticker automáticamente en segundo plano o bajo movimiento reducido.
class LiquidFluidBackground extends StatefulWidget {
  final double opacity;
  const LiquidFluidBackground({super.key, this.opacity = 1.0});

  @override
  State<LiquidFluidBackground> createState() => _LiquidFluidBackgroundState();
}

class _LiquidFluidBackgroundState extends State<LiquidFluidBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _foreground) return;
    _foreground = active;
    _syncTicker();
  }

  void _syncTicker() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_foreground && !reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = NanoThemeExtension.of(context);
    final colors = theme.colors;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _LiquidPainter(
            t: _controller.value,
            colors: colors,
            isDark: NanoPaletteBrightness.isDark(colors),
            opacity: widget.opacity,
          ),
        ),
      ),
    );
  }
}
