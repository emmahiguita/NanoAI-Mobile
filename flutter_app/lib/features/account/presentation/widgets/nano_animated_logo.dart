import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';

/// Logotipo tipográfico "Nano AI" sin imágenes: "Nano" en blanco puro y "AI"
/// con degradado morado→azul→verde animado de forma continua y ligera.
///
/// - Usa `Text.rich` + `TextSpan` + `ShaderMask` (sin PNG).
/// - Aísla el repintado con `RepaintBoundary` y un único `AnimationController`.
/// - Respeta movimiento reducido y pausa el bucle cuando la pantalla no está visible.
class NanoAnimatedLogo extends StatefulWidget {
  const NanoAnimatedLogo({super.key, this.fontSize = 42});

  /// Tamaño base del texto (36–44 sp recomendado).
  final double fontSize;

  @override
  State<NanoAnimatedLogo> createState() => _NanoAnimatedLogoState();
}

class _NanoAnimatedLogoState extends State<NanoAnimatedLogo>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _appResumed = true;

  static const Duration _cycle = Duration(seconds: 8);
  static const List<Color> _colors = [
    Color(0xFFA855F7),
    Color(0xFF38BDF8),
    Color(0xFF34D399),
    Color(0xFFA855F7),
  ];

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(vsync: this, duration: _cycle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (mounted) _syncPlayback();
  }

  /// Animación solo si la pantalla es visible, no hay movimiento reducido y no es test.
  void _syncPlayback() {
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final shouldAnimate =
        _appResumed &&
        TickerMode.of(context) &&
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop &&
        !reduced &&
        !_isWidgetTest;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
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
    final style = TextStyle(
      fontFamily: 'Inter',
      fontSize: widget.fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.7,
      height: 1.0,
      color: Colors.white,
      decoration: TextDecoration.none,
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final angle = _controller.value * 2 * math.pi;
          return Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Nano ', style: style),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (bounds) => SweepGradient(
                      colors: _colors,
                      transform: GradientRotation(angle),
                    ).createShader(bounds),
                    child: Text('AI', style: style),
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          );
        },
      ),
    );
  }
}
