// ignore_for_file: invalid_use_of_visible_for_testing_member
part of 'runtime_engine.dart';

/// Mantiene la carga GGUF iOS separada del supervisor de procesos de Android.
extension _RuntimeIosGgufLifecycle on _RuntimeLocalLifecycle {
  /// Arranca el worker llama.cpp embebido y publica el estado real de la carga.
  Future<EngineStatus> _startIosGguf(String path) async {
    _watchdog.pause();
    state = EngineStatus(
      port: state.port,
      phase: EnginePhase.starting,
      modelPath: path,
    );
    try {
      final ready = await iosGguf.initialize(modelPath: path);
      return state = EngineStatus(
        port: state.port,
        phase: ready ? EnginePhase.ready : EnginePhase.failed,
        modelPath: path,
        reason: ready ? null : 'llama.cpp no confirmó la carga GGUF.',
      );
    } catch (error) {
      return state = EngineStatus(
        port: state.port,
        phase: EnginePhase.failed,
        modelPath: path,
        reason: error.toString(),
      );
    }
  }
}
