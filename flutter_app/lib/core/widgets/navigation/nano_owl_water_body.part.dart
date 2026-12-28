part of 'nano_navigation_owl_face.dart';

/// Evalúa si el búho requiere el bucle continuo de 60 FPS en el cuadro actual.
///
/// En Android ≤ 8 GB (`allowIdleContinuousOwlLoop == false`) solo anima durante
/// interacción real (activo, pulsado o seguimiento de mirada), dejando el GPU en
/// 0 % durante el reposo sobre listas y WebViews.
bool _owlNeedsLiveLoop(NanoNavigationOwlFace face) =>
    NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop ||
    face.active ||
    face.pressed ||
    face.lookOffset != Offset.zero ||
    face.motionLook != null;

/// Coordina el temporizador de reposo y la precarga condicional de poses del búho.
extension _NanoOwlFaceLifecycleHelpers on _NanoNavigationOwlFaceState {
  /// Precarga las poses base solo cuando el perfil de RAM permite ráfaga inicial.
  void _maybePrecacheNormalPack(BuildContext context, int width) {
    if (!_inTickerMode ||
        _cacheWidth == width ||
        !NanoDevicePerformanceTier.instance.allowEagerOwlPrecache) {
      return;
    }
    _cacheWidth = width;
    for (final path in NanoLivingPoseCatalog.normalPack) {
      precacheImage(ResizeImage(AssetImage(path), width: width), context);
    }
  }

  /// Duerme solo después de un periodo continuo y visible de inactividad.
  void _syncIdle(NanoOwlMotionSnapshot? snap) {
    final idle =
        _allowed &&
        !widget.active &&
        !widget.pressed &&
        widget.lookOffset == Offset.zero &&
        widget.motionLook == null &&
        (snap == null || snap.source == NanoOwlSignalSource.idle);
    if (!idle) {
      _idleTimer?.cancel();
      _idleTimer = null;
      _previewSleeping = false;
      return;
    }
    if (_idleTimer != null ||
        _previewSleeping ||
        snap?.emotion == NanoOwlEmotion.dormido) {
      return;
    }
    _idleTimer = Timer(const Duration(seconds: 27), () {
      _idleTimer = null;
      if (!mounted || !_allowed) return;
      if (widget.standalone) {
        _enterPreviewSleep();
      } else {
        ref.read(nanoOwlLivingProvider.notifier).enterSleep();
      }
    });
  }
}

/// Estira la membrana y su reflejo juntos sin cambiar la caja táctil ni los ojos.
class _OwlWaterBody {
  const _OwlWaterBody({
    required this.face,
    required this.direction,
    required this.energy,
    required this.lateral,
    required this.scale,
    required this.lift,
    required this.time,
    required this.sleeping,
    required this.reduced,
  });

  final NanoNavigationOwlFace face;
  final Offset direction;
  final double energy, lateral, scale, lift, time;
  final bool sleeping, reduced;

  /// Dibuja el halo circular limpio con escala isotrópica (sin deformación elíptica).
  /// Evita el estiramiento tipo gelatina que distorsionaba el contorno del búho en el dock.
  Widget layer() {
    final activeMotion = reduced ? 0.0 : energy.clamp(0.0, 0.35).toDouble();
    final extent = face.size * 1.18;
    final dark = face.brightness == Brightness.dark;

    return IgnorePointer(
      child: Transform.scale(
        scale: scale,
        child: OverflowBox(
          minWidth: extent,
          maxWidth: extent,
          minHeight: extent,
          maxHeight: extent,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(extent),
              painter: _WhiteLiquidHaloPainter(
                phase: time,
                morph: activeMotion,
                lookVector: Offset.zero,
                dark: dark,
                active: face.active,
                pressed: face.pressed,
                isSleeping: sleeping,
                featherTexture: _sharedFeatherTexture,
                waterProgram: _sharedLiquidWaterProgram,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
