import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../performance/nano_device_performance_tier.dart';
import '../../theme/nano_motion.dart';
import 'nano_living_pose_catalog.dart';
import 'nano_owl_gyroscope.dart';
import 'nano_owl_living_controller.dart';

part 'nano_owl_pose_frames.part.dart';
part 'nano_owl_liquid_shell.part.dart';
part 'nano_owl_water_body.part.dart';
part 'nano_owl_pose_image.part.dart';
part 'nano_white_liquid_halo_painter.part.dart';
part 'nano_owl_jelly_rim.part.dart';

/// Proyecta el mismo personaje en la barra, el drawer y el overlay de vuelo.
class NanoNavigationOwlFace extends ConsumerStatefulWidget {
  const NanoNavigationOwlFace({
    super.key,
    required this.size,
    required this.brightness,
    this.active = false,
    this.pressed = false,
    this.lookOffset = Offset.zero,
    this.motionLook,
    this.selectedTabIndex = -1,
    this.expressionIndex,
    this.emotionOverride,
    this.standalone = false,
  });

  final double size;
  final Brightness brightness;
  final bool active, pressed, standalone;
  final Offset lookOffset;
  final Offset? motionLook;
  final int selectedTabIndex;
  final int? expressionIndex;
  final NanoOwlEmotion? emotionOverride;

  @override
  ConsumerState<NanoNavigationOwlFace> createState() =>
      _NanoNavigationOwlFaceState();
}

class _NanoNavigationOwlFaceState extends ConsumerState<NanoNavigationOwlFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _repaint;
  late final AppLifecycleListener _lifecycle;
  final _previewClock = Stopwatch();
  Timer? _idleTimer;
  Timer? _settleTimer;
  final _jelly = _OwlJellySpring();
  bool _allowed = false;
  bool _foreground = true;
  bool _inTickerMode = false;
  bool _reduceMotion = false;
  bool _previewSleeping = false;
  int? _cacheWidth;
  NanoOwlDirection _lastDirection = NanoOwlDirection.center;

  /// El ticker repinta solo esta cara. La fase compartida procede del controlador.
  @override
  void initState() {
    super.initState();
    _foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
        WidgetsBinding.instance.lifecycleState == null;
    _repaint = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        _syncVisibility();
        if (mounted) setState(() {});
      },
    );
    Future.wait([_loadSharedFeatherTexture(), _loadSharedLiquidWaterProgram()])
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  /// Respeta movimiento reducido, rutas ocultas y el perfil de RAM antes de
  /// precargar poses para no provocar ráfagas de decodificación al iniciar.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _inTickerMode = TickerMode.of(context);
    _reduceMotion = NanoMotion.reduceMotion(context);
    _maybePrecacheNormalPack(context, _owlCacheWidth(context, widget.size));
    _syncVisibility();
  }

  /// Reactiva o detiene el ticker en vivo cuando cambia el estado interactivo.
  @override
  void didUpdateWidget(covariant NanoNavigationOwlFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncVisibility();
  }

  /// Marca el modo dormido en vistas standalone desde la extensión de ciclo de vida.
  void _enterPreviewSleep() {
    if (mounted) setState(() => _previewSleeping = true);
  }

  /// Pausa animación y giroscopio fuera de pantalla, con movimiento reducido o
  /// en reposo sobre Android ≤ 8 GB para mantener el hilo principal libre.
  void _syncVisibility() {
    final allowed =
        _foreground &&
        _inTickerMode &&
        !_reduceMotion &&
        _owlNeedsLiveLoop(widget);
    if (allowed == _allowed) return;
    _allowed = allowed;
    if (allowed) {
      _settleTimer?.cancel();
      NanoOwlGyroscope.instance.acquire();
      _previewClock.start();
      _repaint.repeat();
    } else {
      NanoOwlGyroscope.instance.release();
      _previewClock.stop();
      // Deja 650 ms para que la gelatina rebote y se asiente antes de dormir el GPU.
      _settleTimer?.cancel();
      _settleTimer = Timer(const Duration(milliseconds: 650), () {
        if (!_allowed) _repaint.stop();
      });
      _idleTimer?.cancel();
      _idleTimer = null;
    }
  }

  /// Libera reloj, giroscopio y listeners al desmontar la cara.
  @override
  void dispose() {
    if (_allowed) NanoOwlGyroscope.instance.release();
    _idleTimer?.cancel();
    _settleTimer?.cancel();
    _previewClock.stop();
    _lifecycle.dispose();
    _repaint.dispose();
    super.dispose();
  }

  /// Emoción, mirada y cuerpo consumen el mismo estado en cada cuadro.
  @override
  Widget build(BuildContext context) {
    final snap = widget.standalone
        ? null
        : (_inTickerMode
              ? ref.watch(nanoOwlLivingProvider)
              : ref.read(nanoOwlLivingProvider));
    final living = widget.standalone
        ? null
        : ref.read(nanoOwlLivingProvider.notifier);
    _syncIdle(snap);
    final emotion =
        widget.emotionOverride ??
        snap?.emotion ??
        (_previewSleeping ? NanoOwlEmotion.dormido : NanoOwlEmotion.normal);
    final idx = widget.expressionIndex;
    final poses = NanoLivingPoseCatalog.allPoses;
    final forcedPose = idx != null && idx >= 0 && idx < poses.length
        ? poses[idx]
        : null;
    return _OwlLiquidFaceShell(
      face: widget,
      emotion: emotion,
      snap: snap,
      repaint: _repaint,
      reduced: NanoMotion.reduceMotion(context),
      elapsed: () => living?.visualTime ?? _previewClock.elapsed,
      pulse: () => living?.pulse ?? (Duration.zero, 0.0),
      forcedPose: forcedPose,
      jelly: _jelly,
      resolveDirection: (look) => _lastDirection = NanoOwlDirection.fromOffset(
        look,
        previous: _lastDirection,
      ),
    );
  }
}
