import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../performance/nano_device_performance_tier.dart';
import '../theme/design_tokens.dart';
import '../theme/nano_motion.dart';

/// Fondo ambiental dinámico de marca compartido por pantallas Nano.
/// En equipos de ≤ 8 GB (`!allowIdleContinuousOwlLoop`), con movimiento reducido
/// o fuera de pantalla (`!TickerMode.of(context)`) usa la versión estática para 0 % GPU.
class NanoAmbientBackground extends StatefulWidget {
  final bool animated;
  final Color? activeAccent;

  const NanoAmbientBackground({
    super.key,
    this.animated = true,
    this.activeAccent,
  });

  @override
  State<NanoAmbientBackground> createState() => _NanoAmbientBackgroundState();
}

class _NanoAmbientBackgroundState extends State<NanoAmbientBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _orbitController;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncOrbit();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncOrbit();
  }

  @override
  void didUpdateWidget(covariant NanoAmbientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animated != oldWidget.animated) _syncOrbit();
  }

  void _syncOrbit() {
    if (!mounted) return;
    final allow =
        widget.animated &&
        _foreground &&
        TickerMode.of(context) &&
        !NanoMotion.reduceMotion(context) &&
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop;
    if (allow) {
      if (!_orbitController.isAnimating) _orbitController.repeat();
    } else if (_orbitController.isAnimating) {
      _orbitController.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _orbitController.dispose();
    super.dispose();
  }

  List<Widget> _buildGlows({
    required NanoColors colors,
    required bool isDark,
    double ox1 = 0,
    double oy1 = 0,
    double ox2 = 0,
    double oy2 = 0,
    double ox3 = 0,
    double oy3 = 0,
  }) {
    final active =
        widget.activeAccent ?? (isDark ? colors.accent : colors.accentCyan);
    return [
      Positioned(
        top: -55 + oy1,
        right: -105 + ox1,
        child: _Glow(
          size: isDark ? 420 : 460,
          color: Color.lerp(colors.primary, active, 0.35)!,
          alpha: isDark ? 0.065 : 0.14,
        ),
      ),
      Positioned(
        bottom: -105 + oy2,
        left: -155 + ox2,
        child: _Glow(
          size: isDark ? 520 : 560,
          color: Color.lerp(colors.secondary, active, 0.45)!,
          alpha: isDark ? 0.045 : 0.12,
        ),
      ),
      if (widget.activeAccent != null)
        Positioned(
          top: 190 + oy3,
          left: 50 + ox3,
          child: _Glow(
            size: isDark ? 260 : 280,
            color: widget.activeAccent!,
            alpha: isDark ? 0.035 : 0.13,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final isDark = NanoPaletteBrightness.isDark(colors);
    final animate =
        widget.animated &&
        !NanoMotion.reduceMotion(context) &&
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop;

    if (!animate) {
      return RepaintBoundary(
        child: ColoredBox(
          color: colors.backgroundPrimary,
          child: Stack(
            fit: StackFit.expand,
            children: _buildGlows(colors: colors, isDark: isDark),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _orbitController,
        builder: (context, _) {
          final t = _orbitController.value * 2 * math.pi;
          return ColoredBox(
            color: colors.backgroundPrimary,
            child: Stack(
              fit: StackFit.expand,
              children: _buildGlows(
                colors: colors,
                isDark: isDark,
                ox1: math.sin(t) * 24.0,
                oy1: math.cos(t * 0.8) * 18.0,
                ox2: math.cos(t + 1.2) * 28.0,
                oy2: math.sin((t + 1.2) * 0.9) * 22.0,
                ox3: math.sin(t + 2.4) * 20.0,
                oy3: math.cos(t + 2.4) * 16.0,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color, required this.alpha});
  final double size;
  final Color color;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.4),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ),
    ),
  );
}
