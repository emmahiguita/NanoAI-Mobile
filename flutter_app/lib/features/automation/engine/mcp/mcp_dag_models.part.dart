part of 'mcp_dag_executor.dart';

/// Contrato de ejecución gobernada inyectado desde [AgentToolDispatcher.runToolGuarded].
typedef GuardedToolRunner =
    Future<ToolOutcome> Function(
      ToolCall call, {
      bool humanInitiated,
      bool confirmed,
      ToolExecutionBudget? budget,
      ExecutionCancellationToken? cancellation,
    });

/// Paso declarativo dentro de un DAG de automatización o herramientas MCP.
class McpDagStep {
  const McpDagStep({
    required this.id,
    required this.call,
    this.dependsOn = const {},
    this.fallbackCall,
  });

  final String id;
  final ToolCall call;
  final Set<String> dependsOn;
  final ToolCall? fallbackCall;
}

/// Resultado individual de un nodo ejecutado dentro de una oleada del DAG.
class McpDagNodeResult {
  const McpDagNodeResult({
    required this.stepId,
    required this.waveIndex,
    required this.outcome,
    required this.elapsedMs,
    this.usedFallback = false,
  });

  final String stepId;
  final int waveIndex;
  final ToolOutcome outcome;
  final int elapsedMs;
  final bool usedFallback;
}

/// Informe consolidado del grafo con métricas reales de aceleración paralela.
class McpDagReport {
  const McpDagReport({
    required this.completed,
    required this.wavesExecuted,
    required this.totalElapsedMs,
    required this.cumulativeWorkMs,
    required this.parallelSpeedup,
    required this.results,
    this.pausedStepId,
    this.pendingConfirmationCall,
    this.error,
  });

  final bool completed;
  final int wavesExecuted;
  final int totalElapsedMs;
  final int cumulativeWorkMs;
  final double parallelSpeedup;
  final Map<String, McpDagNodeResult> results;
  final String? pausedStepId;
  final ToolCall? pendingConfirmationCall;
  final String? error;
}

/// Ordena pasos por oleadas mediante Kahn; rechaza duplicados, huecos y ciclos.
({List<List<McpDagStep>> waves, String? error}) _buildDagWaves(
  List<McpDagStep> steps,
) {
  final byId = <String, McpDagStep>{};
  for (final s in steps) {
    if (byId.containsKey(s.id)) {
      return (waves: const [], error: 'ID duplicado en DAG: ${s.id}');
    }
    byId[s.id] = s;
  }

  final inDegree = <String, int>{for (final s in steps) s.id: 0};
  final dependents = <String, List<String>>{for (final s in steps) s.id: []};
  for (final s in steps) {
    for (final dep in s.dependsOn) {
      if (!byId.containsKey(dep)) {
        return (
          waves: const [],
          error: 'Dependencia inexistente "$dep" en ${s.id}.',
        );
      }
      inDegree[s.id] = inDegree[s.id]! + 1;
      dependents[dep]!.add(s.id);
    }
  }

  var ready = [
    for (final s in steps)
      if (inDegree[s.id] == 0) s,
  ];
  final waves = <List<McpDagStep>>[];
  var visited = 0;

  while (ready.isNotEmpty) {
    waves.add(ready);
    final next = <McpDagStep>[];
    for (final s in ready) {
      visited++;
      for (final childId in dependents[s.id]!) {
        final deg = inDegree[childId]! - 1;
        inDegree[childId] = deg;
        if (deg == 0) next.add(byId[childId]!);
      }
    }
    ready = next;
  }

  if (visited != steps.length) {
    return (waves: const [], error: 'Ciclo detectado en el grafo DAG.');
  }
  return (waves: waves, error: null);
}
