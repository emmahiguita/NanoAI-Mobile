part of 'nano_owl_living_controller.dart';

/// Traduce gestos claros arriba/abajo a emoción estable y deja el resto en
/// seguimiento ocular puro para evitar cambios bruscos de expresión al arrastrar.
NanoOwlEmotion _owlGestureEmotion(Offset look, {required bool upset}) {
  if (upset) return NanoOwlEmotion.enojado;
  if (look.dy <= -0.34) return NanoOwlEmotion.enojado;
  if (look.dy >= 0.34) return NanoOwlEmotion.feliz;
  return NanoOwlEmotion.normal;
}

/// Conserva el contexto de escucha, escritura, reposo y ánimo elegido por el usuario.
mixin _NanoOwlContext on StateNotifier<NanoOwlMotionSnapshot> {
  NanoOwlEmotion? _userMood;

  /// Ánimo fijado manualmente por el usuario (`null` = modo automático).
  NanoOwlEmotion? get userMood => _userMood;

  /// Permite al usuario elegir el ánimo vivo de Nano (o `null` para Automático).
  void setUserMood(NanoOwlEmotion? emotion) {
    _userMood = emotion;
    if (emotion == null) {
      _restoreContextOrIdle();
      return;
    }
    state = state.copyWith(
      emotion: emotion,
      lookVector: Offset.zero,
      source: NanoOwlSignalSource.idle,
      morphImpulse: 0.35,
    );
  }

  /// Actualiza el contexto sin desplazar una interacción de mayor prioridad.
  void syncAppContext({
    required bool isListening,
    required bool isProcessing,
    required bool searchExpanded,
  }) {
    if (isListening == state.isListening &&
        isProcessing == state.isProcessing &&
        searchExpanded == state.isSearchExpanded) {
      return;
    }
    final next = state.copyWith(
      isListening: isListening,
      isProcessing: isProcessing,
      isSearchExpanded: searchExpanded,
    );
    state = next.source.index <= NanoOwlSignalSource.appState.index
        ? _resolveOwlAppContext(next, pinnedMood: _userMood)
        : next;
  }

  /// Activa el modo dormido únicamente en reposo libre sin tareas activas.
  void enterSleep() {
    if (_userMood != null ||
        state.source != NanoOwlSignalSource.idle ||
        state.isListening ||
        state.isProcessing ||
        state.isSearchExpanded ||
        state.emotion == NanoOwlEmotion.dormido) {
      return;
    }
    state = state.copyWith(
      emotion: NanoOwlEmotion.dormido,
      lookVector: Offset.zero,
      morphImpulse: 0.0,
    );
  }

  /// Recupera la expresión del contexto si el búho estaba dormido.
  void wakeFromSleep() {
    if (state.emotion == NanoOwlEmotion.dormido) _restoreContextOrIdle();
  }

  /// Vuelve al contexto o al ánimo fijado por el usuario tras una interacción.
  void _restoreContextOrIdle() =>
      state = _resolveOwlAppContext(state, pinnedMood: _userMood);
}

/// Mapea el contexto actual de la app (o el ánimo elegido por el usuario)
/// a la instantánea de emoción y vector de mirada de Nano.
NanoOwlMotionSnapshot _resolveOwlAppContext(
  NanoOwlMotionSnapshot base, {
  NanoOwlEmotion? pinnedMood,
}) {
  if (pinnedMood != null) {
    return base.copyWith(
      emotion: pinnedMood,
      lookVector: Offset.zero,
      source: NanoOwlSignalSource.idle,
      morphImpulse: 0.0,
    );
  }
  if (base.isListening) {
    return base.copyWith(
      emotion: NanoOwlEmotion.sorprendido,
      lookVector: const Offset(-0.18, -0.55),
      source: NanoOwlSignalSource.appState,
      morphImpulse: 0.55,
    );
  }
  if (base.isProcessing) {
    return base.copyWith(
      emotion: NanoOwlEmotion.pensando,
      lookVector: const Offset(-0.36, -0.32),
      source: NanoOwlSignalSource.appState,
      morphImpulse: 0.35,
    );
  }
  if (base.isSearchExpanded) {
    return base.copyWith(
      emotion: NanoOwlEmotion.pensando,
      lookVector: const Offset(-0.20, -0.48),
      source: NanoOwlSignalSource.appState,
      morphImpulse: 0.22,
    );
  }
  return base.copyWith(
    emotion: NanoOwlEmotion.normal,
    lookVector: Offset.zero,
    source: NanoOwlSignalSource.idle,
    morphImpulse: 0.0,
  );
}
