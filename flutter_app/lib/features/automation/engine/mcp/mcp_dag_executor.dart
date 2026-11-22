/// Orquestador paralelo DAG (Grafo Dirigido Acíclico) gobernado para herramientas.
///
/// Agrupa pasos en oleadas topológicas independientes, las ejecuta en paralelo
/// con `Future.wait` e interpola salidas `{{stepId.output}}` conservando la
/// autorización de [AgentToolDispatcher.runToolGuarded].
library;

import '../execution/tool_call.dart';
import '../execution/tool_outcome.dart';
import '../voice/execution_cancellation.dart';

part 'mcp_dag_models.part.dart';

/// Ejecutor de grafos DAG con detección de ciclos, fallbacks y pausas humanas.
class McpDagExecutor {
  const McpDagExecutor({required GuardedToolRunner runGuarded})
    : _runGuarded = runGuarded;

  final GuardedToolRunner _runGuarded;
  static final RegExp _refPattern = RegExp(r'\{\{([a-zA-Z0-9_.-]+)\.output\}\}');

  /// Ejecuta [steps] por oleadas paralelas respetando dependencias y confirmaciones.
  Future<McpDagReport> execute(
    List<McpDagStep> steps, {
    bool humanInitiated = false,
    ToolExecutionBudget? budget,
    ExecutionCancellationToken? cancellation,
  }) async {
    final plan = _buildDagWaves(steps);
    if (plan.error != null) {
      return _buildReport(
        completed: false,
        wavesExecuted: 0,
        totalElapsedMs: 0,
        cumulativeWorkMs: 0,
        results: const {},
        error: plan.error,
      );
    }

    final totalWatch = Stopwatch()..start();
    final results = <String, McpDagNodeResult>{};
    final activeBudget = budget ?? ToolExecutionBudget();
    var cumulativeWorkMs = 0;
    var wavesExecuted = 0;

    for (var w = 0; w < plan.waves.length; w++) {
      cancellation?.throwIfCancelled();
      wavesExecuted++;
      final waveResults = await Future.wait(
        plan.waves[w].map(
          (step) => _runSingleNode(
            step: step,
            waveIndex: w,
            priorResults: results,
            humanInitiated: humanInitiated,
            budget: activeBudget,
            cancellation: cancellation,
          ),
        ),
      );
      for (final nodeRes in waveResults) {
        results[nodeRes.stepId] = nodeRes;
        cumulativeWorkMs += nodeRes.elapsedMs;
      }

      final pause = waveResults.where((r) => r.outcome.needsConfirmation).firstOrNull;
      if (pause != null) {
        totalWatch.stop();
        return _buildReport(
          completed: false,
          wavesExecuted: wavesExecuted,
          totalElapsedMs: totalWatch.elapsedMilliseconds,
          cumulativeWorkMs: cumulativeWorkMs,
          results: results,
          pausedStepId: pause.stepId,
          pendingCall: pause.outcome.pendingCall,
          error: pause.outcome.feedback,
        );
      }

      final failed = waveResults.where((r) => r.outcome.executionFailed).firstOrNull;
      if (failed != null) {
        totalWatch.stop();
        return _buildReport(
          completed: false,
          wavesExecuted: wavesExecuted,
          totalElapsedMs: totalWatch.elapsedMilliseconds,
          cumulativeWorkMs: cumulativeWorkMs,
          results: results,
          error: 'Paso ${failed.stepId} falló: ${failed.outcome.feedback}',
        );
      }
    }

    totalWatch.stop();
    return _buildReport(
      completed: true,
      wavesExecuted: wavesExecuted,
      totalElapsedMs: totalWatch.elapsedMilliseconds,
      cumulativeWorkMs: cumulativeWorkMs,
      results: results,
    );
  }

  Future<McpDagNodeResult> _runSingleNode({
    required McpDagStep step,
    required int waveIndex,
    required Map<String, McpDagNodeResult> priorResults,
    required bool humanInitiated,
    required ToolExecutionBudget budget,
    required ExecutionCancellationToken? cancellation,
  }) async {
    final sw = Stopwatch()..start();
    var outcome = await _runGuarded(
      _interpolate(step.call, priorResults),
      humanInitiated: humanInitiated,
      budget: budget,
      cancellation: cancellation,
    );
    var usedFallback = false;
    if (outcome.executionFailed && step.fallbackCall != null) {
      usedFallback = true;
      outcome = await _runGuarded(
        _interpolate(step.fallbackCall!, priorResults),
        humanInitiated: humanInitiated,
        budget: budget,
        cancellation: cancellation,
      );
    }
    sw.stop();
    return McpDagNodeResult(
      stepId: step.id,
      waveIndex: waveIndex,
      outcome: outcome,
      elapsedMs: sw.elapsedMilliseconds,
      usedFallback: usedFallback,
    );
  }

  ToolCall _interpolate(ToolCall call, Map<String, McpDagNodeResult> prior) {
    String resolveText(String raw) => raw.replaceAllMapped(_refPattern, (m) {
      return prior[m.group(1)]?.outcome.feedback ?? m.group(0)!;
    });
    final nextArgs = call.args?.map(
      (k, v) => MapEntry(k, v is String ? resolveText(v) : v),
    );
    return ToolCall(
      tool: call.tool,
      selector: call.selector,
      text: call.text == null ? null : resolveText(call.text!),
      key: call.key,
      expect: call.expect,
      args: nextArgs,
    );
  }

  McpDagReport _buildReport({
    required bool completed,
    required int wavesExecuted,
    required int totalElapsedMs,
    required int cumulativeWorkMs,
    required Map<String, McpDagNodeResult> results,
    String? pausedStepId,
    ToolCall? pendingCall,
    String? error,
  }) {
    final denom = totalElapsedMs > 0 ? totalElapsedMs : 1;
    return McpDagReport(
      completed: completed,
      wavesExecuted: wavesExecuted,
      totalElapsedMs: totalElapsedMs,
      cumulativeWorkMs: cumulativeWorkMs,
      parallelSpeedup: cumulativeWorkMs / denom,
      results: Map.unmodifiable(results),
      pausedStepId: pausedStepId,
      pendingConfirmationCall: pendingCall,
      error: error,
    );
  }
}
