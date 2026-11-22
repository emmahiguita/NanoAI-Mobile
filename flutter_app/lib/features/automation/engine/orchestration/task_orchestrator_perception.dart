part of 'task_orchestrator.dart';

/// Comparte el plazo entre candidatos y la lectura de confirmaci?n de pantalla.
final class _PerceptionStepBudget {
  static const _limit = Duration(seconds: 2);
  static const _maxCandidates = 2;
  final _elapsed = Stopwatch();
  int _candidates = 0;

  /// Impide iniciar otro an?lisis si se agotaron las observaciones o el plazo.
  bool takeCandidate() {
    if (_candidates >= _maxCandidates || remaining <= Duration.zero) {
      return false;
    }
    _elapsed.start();
    _candidates++;
    return true;
  }

  Duration get remaining => _limit - _elapsed.elapsed;

  /// Limita la espera del orquestador, incluso si Android termina despu?s.
  Future<T?> within<T>(Future<T?> Function() operation) async {
    final time = remaining;
    if (time <= Duration.zero) return null;
    return operation().timeout(time, onTimeout: () => null);
  }
}

extension _TaskOrchestratorPerception on TaskOrchestrator {
  /// Solo devuelve evidencia accionable si otra lectura confirma la misma pantalla.
  Future<(PerceptionResolved, ScreenGraph)?> _observePerceivedTarget(
    CurrentSituation before,
    String concept,
    _PerceptionStepBudget budget,
  ) async {
    final perceive = _targetPerception;
    final observe = _currentSituationSource;
    if (perceive == null ||
        observe == null ||
        !before.isComplete ||
        before.window == null ||
        before.packageName.isEmpty ||
        !budget.takeCandidate()) {
      return null;
    }

    final result = await budget.within(
      () => perceive(concept, before.packageName),
    );
    if (result is! PerceptionResolved || result.confidence < 0.72) return null;

    final after = await budget.within(observe);
    if (after == null ||
        !after.isComplete ||
        after.window == null ||
        after.packageName != before.packageName ||
        after.screenSignature != before.screenSignature) {
      return null;
    }
    final previousGraph = before.structuralEvidence;
    final currentGraph = after.structuralEvidence;
    final previousAnchor = _groundPerceivedObject(previousGraph, result.object);
    final currentAnchor = _groundPerceivedObject(currentGraph, result.object);
    if (previousAnchor == null || currentAnchor == null) return null;
    // La firma estructural no incluye coordenadas: exige el mismo control
    // antes y despu?s para descartar desplazamientos durante la captura.
    final previousTarget = _clickableTarget(previousGraph, previousAnchor);
    final currentTarget = _clickableTarget(currentGraph, currentAnchor);
    if (previousTarget == null ||
        currentTarget == null ||
        previousTarget.id != currentTarget.id) {
      return null;
    }
    final oldBounds = previousTarget.bounds;
    final newBounds = currentTarget.bounds;
    if ((oldBounds.left, oldBounds.top, oldBounds.right, oldBounds.bottom) !=
        (newBounds.left, newBounds.top, newBounds.right, newBounds.bottom)) {
      return null;
    }
    return (result, currentGraph);
  }

  /// Escalado visual para acción genérica: exige un único control accesible
  /// clicable y no editable en el ScreenGraph capturado por el owner.
  Future<(ResolvedSurface, String)?> _perceivedActionSurface(
    CurrentSituation situation,
    String concept,
    _PerceptionStepBudget budget,
  ) async {
    final observation = await _observePerceivedTarget(
      situation,
      concept,
      budget,
    );
    if (observation == null) return null;
    final (result, graph) = observation;
    final grounded = _groundPerceivedObject(graph, result.object);
    if (grounded == null ||
        grounded.editable ||
        grounded.isEditableRole ||
        _selectedInChain(graph, grounded)) {
      return null;
    }
    final selector = _selectorForPerceivedObject(graph, grounded);
    if (selector == null) return null;
    final source = result.evidence.isEmpty
        ? 'percepción revalidada'
        : '${result.evidence.last.source.name} revalidado';
    return (
      ResolvedSurface(grounded, selector, 'target visual grounded'),
      source,
    );
  }
}
