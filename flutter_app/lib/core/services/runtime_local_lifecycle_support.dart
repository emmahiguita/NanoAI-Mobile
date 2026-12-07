part of 'runtime_engine.dart';

/// Agrupa las reglas de selección y la cola exclusiva del ciclo de motores locales.
extension _RuntimeLocalLifecycleSupport on _RuntimeLocalLifecycle {
  /// Marca los backends que tienen un runtime nativo real en esta plataforma.
  bool get _usesLiteRt => _selectedBackend == ModelBackendType.litertlm;
  bool get _usesMnn => _selectedBackend == ModelBackendType.mnn;
  bool get _usesCactus => _selectedBackend == ModelBackendType.cactus;
  bool get _usesGguf => _selectedBackend == ModelBackendType.gguf;

  /// Serializa cambios de motor y descarta cargas expiradas antes de ejecutarlas.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _lifecycleTail.then((_) {
      ExecutionBudget.current?.check();
      return action();
    });
    _lifecycleTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }
}
