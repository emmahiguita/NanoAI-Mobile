/// Gestión del ciclo de vida del worker isolate TTS (Supertonic/Piper/VITS).
///
/// QUÉ HACE: crea, reutiliza, reemplaza y descarga por inactividad el isolate
/// [SherpaTtsWorker], además de dividir respuestas en oraciones para síntesis en streaming.
/// CÓMO FUNCIONA: serializa el spawn en `_spawning` para evitar workers duplicados y
/// programa un `Timer` de 300 s para hibernar Supertonic cuando no se está usando.
/// POR QUÉ EXISTE: mantiene `sherpa_tts_synthesis_backend.dart` < 200 líneas (SRP).
library;

import 'dart:async';

import '../../../../core/services/voice/sherpa_tts_model_spec.dart';
import 'sherpa_tts_worker.dart';

final class SherpaTtsWorkerPool {
  SherpaTtsWorker? _worker;
  Future<SherpaTtsWorker?>? _spawning;
  Timer? _idleUnloadTimer;

  /// Devuelve un worker listo para [spec]; libera y recrea si cambió el modelo.
  Future<SherpaTtsWorker?> ensureFor(SherpaTtsModelSpec spec) async {
    final current = _worker;
    if (current != null && current.spec.key == spec.key) return current;
    final pending = _spawning;
    if (pending != null) {
      final spawned = await pending;
      if (spawned != null && spawned.spec.key == spec.key) {
        _worker = spawned;
        return spawned;
      }
      spawned?.dispose();
    }
    current?.dispose();
    _worker = null;
    final future = SherpaTtsWorker.spawn(spec: spec);
    _spawning = future;
    try {
      _worker = await future;
      return _worker;
    } finally {
      if (identical(_spawning, future)) _spawning = null;
    }
  }

  /// Libera Supertonic tras 300 s de inactividad (evita recargas constantes de 5-20 s).
  void scheduleIdleUnload({required bool Function() isBusy}) {
    _idleUnloadTimer?.cancel();
    _idleUnloadTimer = Timer(const Duration(seconds: 300), () {
      if (isBusy()) return;
      _worker?.dispose();
      _worker = null;
    });
  }

  /// Divide el texto en oraciones para pre-sintetizar la siguiente en paralelo.
  /// Patrón First-Clause Flush: si el texto total supera 70 caracteres y la primera
  /// oración es larga, corta en la primera coma/punto y coma/dos puntos (18–65 chars)
  /// para reducir el TTFA sin fragmentar la prosodia del resto de la respuesta.
  static List<String> splitSentences(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];
    final parts = trimmed
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return [trimmed];
    if (trimmed.length > 70 && parts.first.length > 65) {
      final clause = RegExp(r'^(.{18,65}?[,;:])\s+(.+)$').firstMatch(parts.first);
      if (clause != null) {
        return [clause.group(1)!.trim(), clause.group(2)!.trim(), ...parts.skip(1)];
      }
    }
    return parts;
  }

  /// Termina el isolate worker y cancela cualquier temporizador pendiente.
  void dispose() {
    _idleUnloadTimer?.cancel();
    _worker?.dispose();
    _worker = null;
  }
}
