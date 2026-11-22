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
    required this.pulse,
    required this.forcedPose,
    required this.resolveDirection,
    required this.jelly,
  });

  final _OwlJellySpring jelly;

  final NanoNavigationOwlFace face;
  final NanoOwlEmotion emotion;
  final NanoOwlMotionSnapshot? snap;
  final Listenable repaint;
  final bool reduced;
  final Duration Function() elapsed;
  final (Duration, double) Function() pulse;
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
                final gyro = reduced || sleeping
                    ? Offset.zero
                    : NanoOwlGyroscope.instance.tilt;
                final gyroBlend = ((gyro.distance - 0.06) / 0.28).clamp(
                  0.0,
                  1.0,
                );
                final idleWithGyro = Offset.lerp(
                  _idleOwlLook(secs),
                  gyro,
                  gyroBlend,
                )!;
                final look = reduced || sleeping
                    ? Offset.zero
                    : tracking
                    ? target
                    : Offset.lerp(smoothLook, idleWithGyro, weights.dy)!;
                final waterVec = tracking ? look : gyro;
                final breathCurve = reduced ? 0.0 : _owlSleepBreath(secs);
                final breathing = reduced
                    ? 1.0
                    : 1.0 + (sleeping ? .024 : .011) * breathCurve;
                final breathLift = reduced
                    ? 0.0
                    : -(sleeping ? 1.3 : 0.45) * breathCurve;
                final (age, strength) = pulse();
                final secondsSincePulse = age.inMicroseconds / 1e6;
                final bounce = reduced
                    ? 0.0
                    : (strength *
                              math.exp(-secondsSincePulse * 6.5) *
                              math.sin(secondsSincePulse * 22))
                          .clamp(-0.06, 0.09);
                final motionDrive = tracking
                    ? look.distance * 1.18
                    : gyro.distance * .72;
                // En reposo suave (0.10) para mostrar vida; al arrastrar o pulsar
                // sube rápido a 1.0 y estira la membrana viscosa blanca sin tocar ojos.
                final waterEnergy = reduced
                    ? 0.0
                    : ((sleeping ? 0.04 : 0.10) +
                              motionDrive +
                              weights.dx * .68 +
                              bounce.abs() * 6.5)
                          .clamp(0.0, 1.0);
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
                // Escala isotrópica acotada y desplazamiento sutil para mantener el rostro
                // anclado al contorno de la membrana sin saltos aparentes de tamaño.
                final isoScale = (breathing + bounce * 0.45).clamp(0.96, 1.045);
                final lateral = tracking
                    ? waterVec.dx.abs().clamp(0.0, 1.0)
                    : 0.0;
                final faceShift = reduced
                    ? Offset.zero
                    : Offset(
                        waterVec.dx * face.size * 0.024,
                        waterVec.dy * face.size * 0.022 + breathLift * 0.65,
                      );
                final water = _OwlWaterBody(
                  face: face,
                  direction: waterVec,
                  energy: jelly.step(waterEnergy, secs, reduced),
                  lateral: lateral,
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
                    Transform.translate(
                      offset: faceShift,
                      child: Transform.scale(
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
                    ),
                    if (water.hasRim) water.layer(rim: true),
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
