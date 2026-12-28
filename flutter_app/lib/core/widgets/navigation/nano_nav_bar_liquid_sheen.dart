import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/ios_resource_optimizer.dart';
import 'nano_nav_bar_elastic_shell.dart';
import 'nano_owl_gyroscope.dart';

part 'nano_nav_bar_liquid_sheen_painter.part.dart';

ui.FragmentProgram? _sharedBarGlassProgram;
Future<ui.FragmentProgram?>? _barGlassLoader;

/// Compila y cachea una sola vez el FragmentShader Liquid Glass de la barra.
Future<ui.FragmentProgram?> _loadBarGlassProgram() =>
    _barGlassLoader ??= () async {
      try {
        return _sharedBarGlassProgram = await ui.FragmentProgram.fromAsset(
          'shaders/nano_bar_liquid_glass.frag',
        );
      } catch (_) {
        return null;
      }
    }();

/// Capa óptica Liquid Glass GPU reactiva a deformación táctil y giroscopio.
///
/// QUÉ HACE: Renderiza el shader SDF [nano_bar_liquid_glass.frag] con bisel
/// refractivo 3D y ondas elásticas desde el punto de toque (con respaldo Canvas).
/// CÓMO FUNCIONA: Solo activa el ticker GPU y el giroscopio durante interacción
/// o energía activa; tras 650 ms en reposo, en segundo plano o en modo eco iOS
/// detiene ambos para evitar consumo a 120 Hz y calentamiento.
/// POR QUÉ: Mantiene la estética Liquid Glass con 0 % de gasto GPU en reposo.
class NanoNavBarLiquidSheen extends StatefulWidget {
  const NanoNavBarLiquidSheen({
    super.key,
    required this.borderRadius,
    required this.isDark,
    required this.accent,
    required this.activeEnergy,
  });

  final BorderRadius borderRadius;
  final bool isDark;
  final Color accent;
  final bool activeEnergy;

  @override
  State<NanoNavBarLiquidSheen> createState() => _NanoNavBarLiquidSheenState();
}

class _NanoNavBarLiquidSheenState extends State<NanoNavBarLiquidSheen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  late final AppLifecycleListener _lifecycle;
  Timer? _settleTimer;
  bool _foreground = true;
  bool _interactive = false;
  bool _running = false;
  bool _syncScheduled = false;
  double _smoothDeform = 0.0;

  @override
  void initState() {
    super.initState();
    _foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
        WidgetsBinding.instance.lifecycleState == null;
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        _sync();
      },
    );
    IosResourceOptimizer.instance.ecoModeNotifier.addListener(_onEcoChanged);
    _loadBarGlassProgram().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _onEcoChanged() {
    if (mounted) _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  /// Enciende el bucle GPU y giroscopio solo si hay interacción/energía activa
  /// y la app está en primer plano sin modo eco; tras 650 ms en reposo los duerme.
  void _sync() {
    if (!mounted) return;
    final allow =
        _foreground &&
        _interactive &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !IosResourceOptimizer.instance.isEcoMode;
    if (allow == _running) return;
    _running = allow;
    if (allow) {
      _settleTimer?.cancel();
      _settleTimer = null;
      NanoOwlGyroscope.instance.acquire();
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      NanoOwlGyroscope.instance.release();
      _settleTimer?.cancel();
      if (!_foreground || IosResourceOptimizer.instance.isEcoMode) {
        _clock.stop();
        _smoothDeform = 0.0;
      } else {
        // Permite 650 ms para asentar la onda elástica antes de dormir el GPU.
        _settleTimer = Timer(const Duration(milliseconds: 650), () {
          if (mounted && !_running) {
            _clock.stop();
            _smoothDeform = 0.0;
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    IosResourceOptimizer.instance.ecoModeNotifier.removeListener(_onEcoChanged);
    if (_running) NanoOwlGyroscope.instance.release();
    _lifecycle.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elastic = NanoBarElasticScope.maybeOf(context);
    final targetDeform = math.max(
      elastic.deform,
      widget.activeEnergy ? 0.35 : 0.0,
    );
    final nowInteractive = targetDeform > 0.01;
    if (nowInteractive != _interactive) {
      _interactive = nowInteractive;
      // Difiere la sincronización GPU/giroscopio al post-frame para no ejecutar
      // efectos secundarios de ticker ni timers durante build().
      if (!_syncScheduled) {
        _syncScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _syncScheduled = false;
          if (mounted) _sync();
        });
      }
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            _smoothDeform += (targetDeform - _smoothDeform) * 0.22;
            return CustomPaint(
              painter: _LiquidBarSheenPainter(
                secs: _clock.value * 12.0,
                tilt: _running ? NanoOwlGyroscope.instance.tilt : Offset.zero,
                touchUv: elastic.touchUv,
                deform: _smoothDeform,
                borderRadius: widget.borderRadius,
                isDark: widget.isDark,
                accent: widget.accent,
                program: _sharedBarGlassProgram,
              ),
            );
          },
        ),
      ),
    );
  }
}
