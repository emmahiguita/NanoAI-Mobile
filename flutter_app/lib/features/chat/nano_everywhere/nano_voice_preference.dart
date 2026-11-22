import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guarda el consentimiento de voz en línea solo para el modo Conversar.
class NanoVoicePreference extends ValueNotifier<bool?> {
  NanoVoicePreference() : super(null) {
    unawaited(_restore());
  }

  static const _key = 'nano_assistant_online_voice';
  bool _disposed = false;

  /// La voz neural en línea queda activa por defecto (con fallback local automático
  /// en NanoSpeechPlayback si no hay red), conservando la preferencia del usuario.
  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_disposed) value = prefs.getBool(_key) ?? true;
    } catch (_) {
      if (!_disposed) value = true;
    }
  }

  /// Aplica la elección del usuario al instante y la conserva tras reiniciar.
  Future<void> select(bool enabled) async {
    if (_disposed || value == null) return;
    value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, enabled);
    } catch (_) {
      // La elección sigue vigente en el panel actual.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
