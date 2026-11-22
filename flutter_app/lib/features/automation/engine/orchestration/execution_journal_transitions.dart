/// Transiciones transaccionales compartidas sobre mapas de [ExecutionJournalEntry].
///
/// Reutilizadas por `SharedPreferencesExecutionJournal` e `InMemoryExecutionJournal`
/// para garantizar comportamiento idéntico en inicio irreversible, consumo de
/// confirmaciones y recuperación de procesos interrumpidos.
library;

import '../governance/action_confirmation.dart';
import 'execution_journal_models.dart';
import 'execution_journal_rules.dart';

/// Intenta transicionar una ejecución autorizada a `executing` sin duplicar commits.
bool tryBeginIrreversibleInMap(
  Map<String, ExecutionJournalEntry> entries,
  ExecutionJournalEntry entry, {
  bool allowPreviouslyUncertain = false,
}) {
  if (!entry.irreversible || entry.status != ExecutionJournalStatus.executing) {
    throw ArgumentError(
      'tryBeginIrreversible requiere una entrada irreversible/executing',
    );
  }
  final sameRun = entries[entry.runId];
  if (sameRun == null ||
      !sameRun.irreversible ||
      sameRun.status != ExecutionJournalStatus.authorized ||
      sameRun.planSignature != entry.planSignature ||
      sameRun.currentStep != entry.currentStep ||
      sameRun.stepId != entry.stepId ||
      sameRun.actionSignature != entry.actionSignature) {
    return false;
  }
  final blocked = entries.values.any(
    (existing) =>
        existing.runId != entry.runId &&
        existing.irreversible &&
        existing.actionSignature == entry.actionSignature &&
        (isActiveCommitStatus(existing.status) ||
            (!allowPreviouslyUncertain && isBlockingUncertainEntry(existing))),
  );
  if (blocked) return false;
  if (allowPreviouslyUncertain) {
    supersedePriorUncertain(entries, entry);
  }
  entries[entry.runId] = entry;
  return true;
}

/// Valida y consume una confirmación pendiente, moviendo el estado a `authorized`.
ExecutionJournalEntry? consumeConfirmationInMap(
  Map<String, ExecutionJournalEntry> entries,
  ActionConfirmation presented,
) {
  final entry = entries[presented.executionId];
  if (entry == null ||
      entry.status != ExecutionJournalStatus.waitingConfirmation) {
    return null;
  }
  final pending = entry.pendingConfirmation;
  if (pending == null || pending.confirmationId != presented.confirmationId) {
    return null;
  }
  final consumed = pending.consumeIfAuthorizes(
    executionId: presented.executionId,
    planSignature: presented.planSignature,
    stepIndex: presented.stepIndex,
    stepId: presented.stepId,
    actionSignature: presented.actionSignature,
  );
  if (!consumed) return null;
  final authorized = entry.copyWith(
    status: ExecutionJournalStatus.authorized,
    verificationState: 'confirmación consumida; acción aún no iniciada',
    timestamp: DateTime.now().toUtc(),
    clearPendingConfirmation: true,
  );
  ensureSafeJournalReplacement(entry, authorized);
  entries[authorized.runId] = authorized;
  return authorized;
}

/// Marca como canceladas o inciertas las ejecuciones abandonadas tras reiniciar.
///
/// Devuelve `true` si modificó al menos una entrada, evitando escrituras a disco
/// innecesarias cuando el journal ya está limpio.
bool recoverInterruptedInMap(
  Map<String, ExecutionJournalEntry> entries, {
  String expiredNote =
      'intención expirada antes de iniciar; no hubo efecto externo',
  String interruptedNote =
      'proceso interrumpido durante commit; requiere reconciliación',
}) {
  final now = DateTime.now().toUtc();
  final staleBefore = now.subtract(kExecutionInterruptionGrace);
  var changed = false;

  for (final entry in [...entries.values]) {
    final abandonedBeforeExecution =
        (entry.status == ExecutionJournalStatus.waitingConfirmation &&
            (entry.pendingConfirmation == null ||
                entry.pendingConfirmation!.expired)) ||
        (entry.status == ExecutionJournalStatus.authorized &&
            entry.timestamp.isBefore(staleBefore));
    if (abandonedBeforeExecution) {
      final updated = entry.copyWith(
        status: ExecutionJournalStatus.cancelled,
        verificationState: expiredNote,
        timestamp: now,
        clearPendingConfirmation: true,
      );
      ensureSafeJournalReplacement(entry, updated);
      entries[entry.runId] = updated;
      changed = true;
      continue;
    }
    final interrupted =
        entry.irreversible &&
        entry.timestamp.isBefore(staleBefore) &&
        isActiveCommitStatus(entry.status);
    if (!interrupted) continue;
    final updated = entry.copyWith(
      status: ExecutionJournalStatus.outcomeUnknown,
      verificationState: interruptedNote,
      timestamp: now,
    );
    ensureSafeJournalReplacement(entry, updated);
    entries[entry.runId] = updated;
    changed = true;
  }
  return changed;
}
