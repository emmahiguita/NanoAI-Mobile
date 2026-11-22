/// Modelos y contrato del journal durable para ejecución exactly-once.
library;

import '../governance/action_confirmation.dart';
import 'task_plan.dart';

/// Estados del ciclo de vida de una entrada en el journal de ejecución.
///
/// El orden progresa desde planificación/autorización hasta ejecución,
/// verificación o estados terminales/inciertos que bloquean reintentos ciegos.
enum ExecutionJournalStatus {
  planned,
  waitingConfirmation,
  authorized,
  executing,
  executed,
  verifying,
  verified,
  completedUnverified,
  outcomeUnknown,
  failed,
  cancelled,
}

/// Registro persistente de una ejecución o commit irreversible.
///
/// Conecta el plan semántico (`planSignature`, `goalFingerprint`, `stepId`)
/// con la confirmación humana (`pendingConfirmation`) y la evidencia requerida
/// por paso (`evidenceByStep`) para impedir duplicados ante reinicios.
final class ExecutionJournalEntry {
  final String runId;
  final String planSignature;
  final String goalFingerprint;
  final int currentStep;
  final String stepId;
  final ExecutionJournalStatus status;
  final bool irreversible;
  final String actionSignature;
  final String verificationState;
  final DateTime timestamp;
  final String? supersededByRunId;
  final ActionConfirmation? pendingConfirmation;
  final Map<String, RequiredEvidence> evidenceByStep;

  /// Acción semántica del TaskPlan (vocabulario [kTaskSemanticActionNames]).
  /// '' = la traza no proviene de un plan semántico (p. ej. tool-calling
  /// directo): honesta ausencia, jamás se inventa una.
  final String semanticAction;

  const ExecutionJournalEntry({
    required this.runId,
    required this.planSignature,
    required this.goalFingerprint,
    required this.currentStep,
    required this.stepId,
    required this.status,
    required this.irreversible,
    required this.actionSignature,
    required this.verificationState,
    required this.timestamp,
    this.supersededByRunId,
    this.pendingConfirmation,
    this.evidenceByStep = const {},
    this.semanticAction = '',
  });

  /// Devuelve una copia inmutable actualizando solo los campos de transición.
  ExecutionJournalEntry copyWith({
    ExecutionJournalStatus? status,
    String? verificationState,
    DateTime? timestamp,
    String? supersededByRunId,
    ActionConfirmation? pendingConfirmation,
    bool clearPendingConfirmation = false,
  }) => ExecutionJournalEntry(
    runId: runId,
    planSignature: planSignature,
    goalFingerprint: goalFingerprint,
    currentStep: currentStep,
    stepId: stepId,
    status: status ?? this.status,
    irreversible: irreversible,
    actionSignature: actionSignature,
    verificationState: verificationState ?? this.verificationState,
    timestamp: timestamp ?? this.timestamp,
    supersededByRunId: supersededByRunId ?? this.supersededByRunId,
    pendingConfirmation: clearPendingConfirmation
        ? null
        : pendingConfirmation ?? this.pendingConfirmation,
    evidenceByStep: evidenceByStep,
    semanticAction: semanticAction,
  );

  /// Serializa la entrada manteniendo compatibilidad de rollback para `authorized`.
  Map<String, Object?> toJson() => {
    'runId': runId,
    'planSignature': planSignature,
    'goalFingerprint': goalFingerprint,
    'currentStep': currentStep,
    'stepId': stepId,
    // Compatibilidad de rollback: una versión anterior interpreta este estado
    // como una confirmación pendiente sin token y, por tanto, falla cerrada.
    'status': status == ExecutionJournalStatus.authorized
        ? ExecutionJournalStatus.waitingConfirmation.name
        : status.name,
    if (status == ExecutionJournalStatus.authorized)
      'authorizationState': ExecutionJournalStatus.authorized.name,
    'irreversible': irreversible,
    'actionSignature': actionSignature,
    'verificationState': verificationState,
    'timestamp': timestamp.toUtc().toIso8601String(),
    if (supersededByRunId != null) 'supersededByRunId': supersededByRunId,
    'pendingConfirmation': pendingConfirmation?.toJson(),
    'evidenceByStep': {
      for (final entry in evidenceByStep.entries) entry.key: entry.value.name,
    },
    if (semanticAction.isNotEmpty) 'semanticAction': semanticAction,
  };

  /// Reconstruye una entrada desde JSON normalizando fechas a UTC.
  factory ExecutionJournalEntry.fromJson(Map<String, Object?> json) {
    final pending = json['pendingConfirmation'];
    final evidence = json['evidenceByStep'];
    return ExecutionJournalEntry(
      runId: json['runId'] as String,
      planSignature: json['planSignature'] as String,
      goalFingerprint: json['goalFingerprint'] as String,
      currentStep: json['currentStep'] as int,
      stepId: json['stepId'] as String,
      status:
          json['authorizationState'] == ExecutionJournalStatus.authorized.name
          ? ExecutionJournalStatus.authorized
          : ExecutionJournalStatus.values.byName(json['status'] as String),
      irreversible: json['irreversible'] == true,
      actionSignature: json['actionSignature'] as String,
      verificationState: json['verificationState'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String).toUtc(),
      supersededByRunId: json['supersededByRunId'] as String?,
      pendingConfirmation: pending is Map
          ? ActionConfirmation.fromJson(
              pending.map((key, value) => MapEntry('$key', value)),
            )
          : null,
      evidenceByStep: evidence is Map
          ? {
              for (final entry in evidence.entries)
                '${entry.key}': RequiredEvidence.values.byName(
                  '${entry.value}',
                ),
            }
          : const {},
      semanticAction: json['semanticAction'] as String? ?? '',
    );
  }
}

/// Puerto de persistencia y coordinación transaccional para ejecuciones.
abstract interface class ExecutionJournal {
  Future<void> save(ExecutionJournalEntry entry);
  Future<ExecutionJournalEntry?> load(String runId);
  Future<List<ExecutionJournalEntry>> all();
  Future<bool> tryBeginIrreversible(
    ExecutionJournalEntry entry, {
    bool allowPreviouslyUncertain = false,
  });
  Future<ExecutionJournalEntry?> consumeConfirmation(
    ActionConfirmation confirmation,
  );
  Future<void> recoverInterrupted();
}
