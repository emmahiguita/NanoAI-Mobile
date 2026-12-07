import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';

/// Ilustración animada de Nano Owl sin halo circular ni plumas laterales.
/// Se integra sobre la foto de mensajería del login y pausa el bucle en
/// Android ≤ 8 GB, con teclado abierto, app en segundo plano o movimiento reducido.
class FrostOwlArtwork extends StatefulWidget {
  const FrostOwlArtwork({super.key, this.size = 156});
  final double size;

  @override
  State<FrostOwlArtwork> createState() => _FrostOwlArtworkState();
}

class _FrostOwlArtworkState extends State<FrostOwlArtwork>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const List<String> _blinkFrames = [
    'assets/owl/blink/owl_blink_01.webp',
    'assets/owl/blink/owl_blink_02.webp',
    'assets/owl/blink/owl_blink_05.webp',
    'assets/owl/blink/owl_blink_03.webp',
    'assets/owl/blink/owl_blink_04.webp',
  ];

  late final AnimationController _controller;
  bool _appResumed = true;

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
      value: 0.15,
    );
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

  /// Activa o pausa el bucle según visibilidad, accesibilidad y teclado virtual.
  void _syncPlayback() {
    final media = MediaQuery.maybeOf(context);
    final keyboardOpen = (media?.viewInsets.bottom ?? 0) > 40;
    final reducedMotion = media?.disableAnimations ?? false;
    final shouldAnimate =
        _appResumed &&
        TickerMode.of(context) &&
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop &&
        !keyboardOpen &&
        !reducedMotion &&
        !_isWidgetTest;

    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.15;
    }
  }

  /// Selecciona el fotograma de parpadeo natural dentro del ciclo de 4.8 s.
  String _resolveBlinkAsset(double t) {
    if (t < 0.86 || t > 0.96) return _blinkFrames[0];
    final local = (t - 0.86) / 0.10;
    if (local < 0.20) return _blinkFrames[1];
    if (local < 0.36) return _blinkFrames[2];
    if (local < 0.46) return _blinkFrames[3];
    if (local < 0.58) return _blinkFrames[4];
    if (local < 0.72) return _blinkFrames[3];
    if (local < 0.86) return _blinkFrames[2];
    return _blinkFrames[1];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _syncPlayback();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final owlPx = (widget.size * 0.88 * dpr).round().clamp(96, 384);
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size * 1.06,
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final phase = _controller.value * 2 * math.pi;
              final wave = math.sin(phase);
              final pulse = (wave + 1) * 0.5;

              return Transform.translate(
                offset: Offset(0, wave * -3.5),
                child: Transform.scale(
                  scale: 1.0 + (pulse * 0.024),
                  child: Image.asset(
                    _resolveBlinkAsset(_controller.value),
                    width: widget.size * 0.88,
                    height: widget.size * 0.88,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    cacheWidth: owlPx,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
