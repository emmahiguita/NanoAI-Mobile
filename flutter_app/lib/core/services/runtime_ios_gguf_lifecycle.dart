// ignore_for_file: invalid_use_of_visible_for_testing_member
part of 'runtime_engine.dart';

/// Mantiene la carga GGUF iOS separada del supervisor de procesos de Android.
extension _RuntimeIosGgufLifecycle on _RuntimeLocalLifecycle {
  /// Devuelve un motivo claro si [target] no está soportado en la plataforma actual.
  String? _unsupportedBackendReason(ModelBackendType target) {
    if (Platform.isIOS && target != ModelBackendType.gguf) {
      return 'El motor ${target.name} solo está disponible en Android. En iOS selecciona un modelo GGUF o una API remota.';
    }
    if (target != ModelBackendType.litertlm &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return 'El motor ${target.name} solo corre en móvil. En PC selecciona un modelo GGUF, Ollama o LiteRT-LM.';
    }
    return null;
  }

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
