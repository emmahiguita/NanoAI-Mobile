import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/nano_motion.dart';
import 'nano_owl_living_models.dart';

part 'nano_owl_living_context.part.dart';

/// Bus reactivo unificado de movimiento y emociones para Nano Living Character.
/// Arbitra entre gestos, scroll, pestañas, racha de toques, contexto e inactividad.
final nanoOwlLivingProvider =
    StateNotifierProvider<NanoOwlLivingController, NanoOwlMotionSnapshot>(
      (ref) => NanoOwlLivingController(),
    );

class NanoOwlLivingController extends StateNotifier<NanoOwlMotionSnapshot>
    with _NanoOwlContext {
  NanoOwlLivingController() : super(const NanoOwlMotionSnapshot());

  Timer? _decayTimer;
  Timer? _scrollResetTimer;
  int _lastScrollMs = 0;
  int _tapStreak = 0;
  Object? _gestureOwner;
  final _visualClock = Stopwatch()..start();
  Duration? _pulseAt;
  double _pulseStrength = 0.0;

  /// Comparte la fase del personaje sin exigir un ticker cuando está oculto.
  Duration get visualTime => _visualClock.elapsed;

  /// Entrega la antigüedad e intensidad del último impulso a cualquier rostro.
  (Duration, double) get pulse {
    final at = _pulseAt;
    return at == null
        ? (Duration.zero, 0.0)
        : (visualTime - at, _pulseStrength);
  }

  @override
  void dispose() {
    _decayTimer?.cancel();
    _scrollResetTimer?.cancel();
    _visualClock.stop();
    super.dispose();
  }

  /// Prioridad máxima: sigue el arrastre del búho arriba/abajo/izquierda/derecha.
  void reportGestureMotion(
    Object owner,
    Offset normalizedLook, {
    bool shakeDetected = false,
  }) {
    if (_gestureOwner != null && !identical(_gestureOwner, owner)) return;
    _gestureOwner = owner;
    _decayTimer?.cancel();
    _scrollResetTimer?.cancel();
    _tapStreak = 0;
    final upset =
        shakeDetected ||
        (_pulseAt != null &&
            state.emotion == NanoOwlEmotion.enojado &&
            pulse.$1 < const Duration(milliseconds: 500));
    if (shakeDetected) _recordPulse(1.0);
    state = state.copyWith(
      emotion: _owlGestureEmotion(normalizedLook, upset: upset),
      lookVector: normalizedLook,
      source: NanoOwlSignalSource.gesture,
      morphImpulse: shakeDetected ? 1.0 : 0.78,
      impulseNonce: shakeDetected ? state.impulseNonce + 1 : state.impulseNonce,
    );
  }

  /// Finaliza el gesto de arrastre; una cancelación brusca dispara breve enojo.
  void endGestureMotion(
    Object owner, {
    bool cancelled = false,
    bool landed = false,
  }) {
    if (!identical(_gestureOwner, owner)) return;
    _gestureOwner = null;
    if (cancelled && state.lookVector.distance > 0.35) {
      _emitReaction(
        NanoOwlEmotion.enojado,
        Offset.zero,
        0.9,
        const Duration(milliseconds: 1300),
      );
      return;
    }
    if (landed && state.emotion != NanoOwlEmotion.normal) {
      state = state.copyWith(
        source: NanoOwlSignalSource.reaction,
        lookVector: Offset.zero,
        morphImpulse: 0,
      );
      _decayTimer = Timer(NanoMotionDurations.standard, _restoreContextOrIdle);
      return;
    }
    _restoreContextOrIdle();
  }

  /// Sigue el deslizamiento horizontal del dedo sobre la cápsula de pestañas.
  void reportTabStripDrag(double normalizedX) {
    if (state.source.index > NanoOwlSignalSource.tabStrip.index) return;
    _scrollResetTimer?.cancel();
    state = state.copyWith(
      emotion: NanoOwlEmotion.normal,
      lookVector: Offset(normalizedX.clamp(-0.88, 0.88), -0.06),
      source: NanoOwlSignalSource.tabStrip,
      morphImpulse: 0.35,
    );
  }

  void endTabStripDrag() {
    if (state.source == NanoOwlSignalSource.tabStrip) _restoreContextOrIdle();
  }

  /// Conecta el scroll real (vertical u horizontal) de la vista activa con throttle.
  void reportScrollDelta(double dy, double dx) {
    if (state.source.index > NanoOwlSignalSource.scroll.index) return;
    if (dy.abs() <= 3.5 && dx.abs() <= 3.5) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastScrollMs < 75) return;
    _lastScrollMs = now;
    state = state.copyWith(
      emotion: NanoOwlEmotion.normal,
      lookVector: Offset(
        (dx / 24.0).clamp(-0.75, 0.75),
        (dy / 24.0).clamp(-0.75, 0.75),
      ),
      source: NanoOwlSignalSource.scroll,
      morphImpulse: 0.25,
    );
    _scrollResetTimer?.cancel();
    _scrollResetTimer = Timer(const Duration(milliseconds: 520), () {
      if (state.source == NanoOwlSignalSource.scroll) _restoreContextOrIdle();
    });
  }

  /// Reacciona al cambio de destino (Inicio / Modelos / Terminal) mirando hacia él.
  void reportTabSelected(int tabIndex) {
    if (_gestureOwner != null) return;
    final look = tabIndex == 0
        ? const Offset(-0.75, -0.08)
        : (tabIndex == 1
              ? const Offset(-0.48, -0.45)
              : const Offset(-0.30, 0.40));
    final emo = tabIndex == 1
        ? NanoOwlEmotion.sorprendido
        : NanoOwlEmotion.feliz;
    _emitReaction(emo, look, 0.92, const Duration(milliseconds: 1400));
  }

  /// Escala emociones cariñosas según racha de toques consecutivos sobre el búho.
  void reportTapPress() {
    if (_gestureOwner != null) return;
    _tapStreak = (_tapStreak + 1).clamp(1, 4);
    final emo = _tapStreak >= 3
        ? NanoOwlEmotion.enamoradoNivel2
        : (_tapStreak == 2 ? NanoOwlEmotion.enamorado : NanoOwlEmotion.feliz);
    _emitReaction(
      emo,
      const Offset(0.0, -0.25),
      1.0,
      const Duration(milliseconds: 2300),
    );
  }

  /// Reemplaza la reacción anterior y registra un impulso compartido.
  void _emitReaction(
    NanoOwlEmotion emo,
    Offset look,
    double impulse,
    Duration decay,
  ) {
    _decayTimer?.cancel();
    _recordPulse(impulse);
    state = state.copyWith(
      emotion: emo,
      lookVector: look,
      source: NanoOwlSignalSource.reaction,
      morphImpulse: impulse,
      impulseNonce: state.impulseNonce + 1,
    );
    _decayTimer = Timer(decay, () {
      _tapStreak = 0;
      _restoreContextOrIdle();
    });
  }

  /// Fija una referencia de tiempo común para que el vuelo conserve el impulso.
  void _recordPulse(double strength) {
    _pulseAt = visualTime;
    _pulseStrength = strength;
  }
}
