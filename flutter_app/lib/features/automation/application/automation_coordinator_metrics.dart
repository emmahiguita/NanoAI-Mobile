part of 'automation_coordinator.dart';

/// Acumulador de métricas C14 y estado transitorio para una ejecución.
///
/// Qué hace: centraliza los contadores de latencia, hits de cache, pasos
/// cross-app y modo de selección de candidatos durante `execute()`.
/// Cómo funciona: expone campos mutables actualizados por las fases de
/// planeación/ejecución y construye el evento inmutable [C14Execution] al
/// finalizar.
/// Por qué existe: elimina ~15 variables locales y el closure `emit()` del
/// cuerpo de `execute()`, reduciendo ruido y manteniendo el flujo legible.
class _CoordinatorMetrics {
  _CoordinatorMetrics({required this.goalText, this.runExpectation});

  final String goalText;
  final Stopwatch sw = Stopwatch()..start();

  bool cacheHit = false;
  Duration llmLatency = Duration.zero;
  Duration toolLatency = Duration.zero;
  int generatedCount = 0;
  int rejectedCount = 0;
  int steps = 0;
  int candidateCount = 0;
  String selectionMode = 'none';
  bool koogInvoked = false;
  bool legacyFallback = false;
  Duration candidateLatency = Duration.zero;
  int taskStepsCount = 0;
  bool zeroLlmTask = false;
  bool deterministicCrossAppAttempted = false;
  bool semanticFallbackAttempted = false;
  GoalExpectation? runExpectation;
  bool outputProvesGoal = false;

  void emit(void Function(C14Execution)? sink, AutomationResult r) {
    if (sink == null) return;
    sink(
      C14Execution(
        goal: goalText,
        planValid: r.status != AutomationResultStatus.noPlan,
        toolsGenerated: generatedCount,
        toolsRejected: rejectedCount,
        steps: steps,
        path: cacheHit ? 'cache' : (generatedCount > 0 ? 'llm' : 'none'),
        llmLatency: llmLatency,
        toolLatency: toolLatency,
        verification: r.status,
        retries: 0,
        replans: 0,
        cacheHit: cacheHit,
        goalSuccess: r.isVerifiedSuccess,
        totalLatency: sw.elapsed,
        candidateCount: candidateCount,
        selectionMode: selectionMode,
        koogInvoked: koogInvoked,
        legacyFallback: legacyFallback,
        candidateLatency: candidateLatency,
        taskSteps: taskStepsCount,
        zeroLlmTask: zeroLlmTask,
      ),
    );
  }
}
