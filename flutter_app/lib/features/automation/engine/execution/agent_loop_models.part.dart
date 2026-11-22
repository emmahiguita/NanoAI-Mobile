part of 'agent_loop.dart';

/// Acciones que el loop puede orquestar (ISP: la mínima necesaria).
enum AgentAction { tap, setText }

/// Un paso atómico del plan: qué actuar + qué verificar después.
/// Value object puro — no ejecuta nada (SRP).
class AgentStep {
  /// Identificador legible para traces y el resumen de fallo.
  final String id;

  /// Selector del nodo objetivo (RESOLVE).
  final NanoSelector selector;

  /// Acción a ejecutar.
  final AgentAction action;

  /// Texto a escribir — solo para [AgentAction.setText].
  final String? text;

  /// Postcondiciones a verificar tras la acción.
  final ActionExpectation expectation;

  /// Se conserva para compatibilidad de planes serializados previos. El loop
  /// de producción no repite ACT: verifica una sola ejecución y devuelve la
  /// incertidumbre al llamador.
  @Deprecated('AgentLoop no reintenta acciones mutantes')
  final int maxAttempts;

  const AgentStep({
    required this.id,
    required this.selector,
    required this.action,
    this.text,
    required this.expectation,
    this.maxAttempts = 1,
  });
}

/// Resultado de un paso: ejecución + verificación + reintentos (evidencia
/// completa para RECORD). [verification] es null si la ACT falló y no se
/// llegó a verificar.
class AgentStepResult {
  final AgentStep step;
  final AgentExecutionResult execution;
  final VerificationOutcome? verification;
  final int attempts;

  const AgentStepResult({
    required this.step,
    required this.execution,
    required this.verification,
    required this.attempts,
  });

  bool get succeeded => execution.ok && (verification?.isVerified ?? false);
}

/// Resultado del bucle completo.
class AgentLoopResult {
  final bool completed;

  /// Resultados de los pasos ejecutados (hasta el fallo, inclusive).
  final List<AgentStepResult> steps;

  /// Paso que abortó el plan (null si [completed]).
  final AgentStepResult? failedStep;

  /// Resumen legible en español para UI/traces.
  final String summary;

  const AgentLoopResult({
    required this.completed,
    required this.steps,
    required this.failedStep,
    required this.summary,
  });
}
