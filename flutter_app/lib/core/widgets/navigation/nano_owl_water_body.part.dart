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

  /// Sin anillo/borde perimetral alrededor del búho en la barra de navegación.
  bool get hasRim => false;

  /// Membrana viscoelástica tipo gelatina con conservación exacta de área
  /// (`length * thickness == scale²`): `energy` viene del resorte subamortiguado,
  /// así que se estira (hasta 22 %) y al soltar se encoge (valores negativos)
  /// antes de asentarse. Los ojos y el rostro nunca se deforman.
  Widget layer({bool rim = false}) {
    final jelly = reduced ? 0.0 : energy.clamp(-0.45, 1.25).toDouble();
    final activeMotion = jelly.clamp(0.0, 1.0).toDouble();
    final angle = direction.distanceSquared > .001
        ? math.atan2(direction.dy, direction.dx)
        : 0.0;
    final stretch = 1.0 + 0.22 * jelly;
    final length = scale * stretch;
    final thickness = scale / stretch;
    final pull = direction * (face.size * 0.06 * activeMotion);
    final matrix = Matrix4.identity()
      ..translateByDouble(pull.dx, lift + pull.dy, 0, 1)
      ..rotateZ(angle)
      ..scaleByDouble(length, thickness, 1, 1)
      ..rotateZ(-angle);
    final extent = face.size * 1.12;
    final dark = face.brightness == Brightness.dark;

    return IgnorePointer(
      child: Transform(
        alignment: Alignment.center,
        transform: matrix,
        child: OverflowBox(
          minWidth: extent,
          maxWidth: extent,
          minHeight: extent,
          maxHeight: extent,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(extent),
              painter: rim
                  ? _OwlPlasmaRimPainter(
                      phase: time,
                      energy: activeMotion,
                      dark: dark,
                      glow: !NanoDevicePerformanceTier.instance.isLowRam,
                    )
                  : _WhiteLiquidHaloPainter(
                      phase: time,
                      morph: activeMotion,
                      lookVector: direction,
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
