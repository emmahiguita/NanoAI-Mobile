part of 'nano_navigation_owl_face.dart';

/// Une mirada, reflejos y respiración orgánica 1:1 sin deformar los ojos.
class _OwlLiquidFaceShell extends StatelessWidget {
  const _OwlLiquidFaceShell({
    required this.face,
    required this.emotion,
    required this.snap,
    required this.repaint,
    required this.reduced,
    required this.elapsed,
    required this.forcedPose,
    required this.resolveDirection,
  });

  final NanoNavigationOwlFace face;
  final NanoOwlEmotion emotion;
  final NanoOwlMotionSnapshot? snap;
  final Listenable repaint;
  final bool reduced;
  final Duration Function() elapsed;
  final String? forcedPose;
  final NanoOwlDirection Function(Offset look) resolveDirection;

  /// Dibuja el contorno y la cara con la misma pose, deformación y luz.
  @override
  Widget build(BuildContext context) {
    final sleeping = emotion == NanoOwlEmotion.dormido && forcedPose == null;
    final gesture = snap?.source == NanoOwlSignalSource.gesture;
    final tracking =
        gesture || face.motionLook != null || face.lookOffset != Offset.zero;
    final followsIdle =
        face.motionLook == null &&
        face.lookOffset == Offset.zero &&
        (snap?.source ?? NanoOwlSignalSource.idle) == NanoOwlSignalSource.idle;
    final target =
        face.motionLook ??
        (face.standalone || face.lookOffset != Offset.zero
            ? face.lookOffset
            : snap?.lookVector ?? Offset.zero);
    final cacheWidth = _owlCacheWidth(context, face.size);

    return SizedBox.square(
      dimension: face.size,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(
            end: reduced || sleeping || tracking ? Offset.zero : target,
          ),
          duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
          curve: Curves.easeOutCubic,
          builder: (context, smoothLook, _) => TweenAnimationBuilder<Offset>(
            tween: Tween(
              end: Offset(
                face.pressed ? 1 : (face.active ? .35 : 0),
                !reduced && !sleeping && followsIdle ? 1 : 0,
              ),
            ),
            duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
            curve: Curves.easeOutCubic,
            builder: (context, weights, _) => AnimatedBuilder(
              animation: repaint,
              builder: (context, _) {
                final secs = reduced ? 0.0 : elapsed().inMicroseconds / 1e6;
                final phase = secs * (math.pi * 2 / 4.8);
                final look = reduced || sleeping
                    ? Offset.zero
                    : tracking
                    ? target
                    : smoothLook;
                final breathCurve = reduced ? 0.0 : _owlSleepBreath(secs);
                final breathing = reduced
                    ? 1.0
                    : 1.0 + (sleeping ? .012 : .005) * breathCurve;
                final breathLift = 0.0;
                final waterEnergy = reduced
                    ? 0.0
                    : (weights.dx * 0.35).clamp(0.0, 0.35);
                final blink = reduced || sleeping || gesture
                    ? 0.0
                    : _owlBlink(secs);
                final sleepPhase = sleeping
                    ? (secs / 2.8).floor() %
                          NanoLivingPoseCatalog.dormidoPack.length
                    : 0;
                final stableDir = resolveDirection(look);
                final basePose =
                    forcedPose ??
                    NanoLivingPoseCatalog.resolvePose(
                      look: look,
                      active: face.active,
                      pressed: face.pressed,
                      emotion: emotion,
                      sleepPhase: sleepPhase,
                      previousDirection: stableDir,
                    );
                final pose = forcedPose == null
                    ? NanoLivingPoseCatalog.blinkPose(
                        blink,
                        basePose: basePose,
                        emotion: emotion,
                      )
                    : basePose;
                final isoScale = breathing.clamp(0.985, 1.015);
                final water = _OwlWaterBody(
                  face: face,
                  direction: Offset.zero,
                  energy: waterEnergy,
                  lateral: 0.0,
                  scale: isoScale,
                  lift: breathLift,
                  time: secs,
                  sleeping: sleeping,
                  reduced: reduced,
                );
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    water.layer(),
                    Transform.scale(
                      scale: isoScale,
                      child: _OwlPortrait(
                        pose: pose,
                        size: face.size * 1.04,
                        cacheWidth: cacheWidth,
                        reduced: reduced,
                        look: look,
                        phase: phase,
                        blink: blink,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
