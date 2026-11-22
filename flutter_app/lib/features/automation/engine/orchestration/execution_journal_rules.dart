/// Invariantes y reconciliación de entradas para el ExecutionJournal.
///
/// Define qué estados bloquean reintentos (`_isActiveCommit`,
/// `_isBlockingUncertain`) y cómo se reconcilian entradas inciertas previas.
library;

import 'execution_journal_models.dart';

/// Ventana de gracia tras la cual un commit activo sin progreso se marca incierto.
const kExecutionInterruptionGrace = Duration(minutes: 2);

/// Indica si el estado corresponde a un commit en curso o pendiente de verificar.
bool isActiveCommitStatus(ExecutionJournalStatus status) =>
    status == ExecutionJournalStatus.executing ||
    status == ExecutionJournalStatus.executed ||
    status == ExecutionJournalStatus.verifying;

bool _isFrozenUncertain(ExecutionJournalStatus status) =>
    status == ExecutionJournalStatus.completedUnverified ||
    status == ExecutionJournalStatus.outcomeUnknown;

/// Indica si la entrada representa un resultado incierto aún no reemplazado.
bool isBlockingUncertainEntry(ExecutionJournalEntry entry) =>
    _isFrozenUncertain(entry.status) && entry.supersededByRunId == null;

/// Impide sobrescribir transacciones irreversibles activas o con resultado incierto.
void ensureSafeJournalReplacement(
  ExecutionJournalEntry? existing,
  ExecutionJournalEntry replacement,
) {
  if (existing == null || !existing.irreversible) return;
  final replacesFrozen =
      _isFrozenUncertain(existing.status) &&
      (replacement.status != existing.status ||
          replacement.actionSignature != existing.actionSignature);
  final replacesActiveAction =
      isActiveCommitStatus(existing.status) &&
      (replacement.actionSignature != existing.actionSignature ||
          replacement.status == ExecutionJournalStatus.planned ||
          replacement.status == ExecutionJournalStatus.waitingConfirmation);
  if (replacesFrozen || replacesActiveAction) {
    throw StateError(
      'una transacción irreversible activa o incierta no puede sobrescribirse',
    );
  }
}

/// Marca entradas inciertas previas de la misma acción como reemplazadas por [replacement].
void supersedePriorUncertain(
  Map<String, ExecutionJournalEntry> entries,
  ExecutionJournalEntry replacement,
) {
  for (final prior in [...entries.values]) {
    if (prior.runId == replacement.runId ||
        prior.actionSignature != replacement.actionSignature ||
        !isBlockingUncertainEntry(prior)) {
      continue;
    }
    entries[prior.runId] = prior.copyWith(
      supersededByRunId: replacement.runId,
      verificationState:
          '${prior.verificationState}; reemplazado por una nueva ejecución '
          'confirmada (${replacement.runId})',
    );
  }
}

/// Reconcilia datos previos a `supersededByRunId` cuando existe un `verified` posterior.
///
/// Una ejecución verificada posterior con la misma firma demuestra que hubo una
/// repetición explícita completa; no afirma cuál fue el resultado remoto previo.
void reconcileSupersededByVerified(Map<String, ExecutionJournalEntry> entries) {
  final latestVerified = <String, ExecutionJournalEntry>{};
  for (final entry in entries.values) {
    if (entry.status != ExecutionJournalStatus.verified) continue;
    final current = latestVerified[entry.actionSignature];
    if (current == null || entry.timestamp.isAfter(current.timestamp)) {
      latestVerified[entry.actionSignature] = entry;
    }
  }
  for (final prior in [...entries.values]) {
    if (!isBlockingUncertainEntry(prior)) continue;
    final replacement = latestVerified[prior.actionSignature];
    if (replacement == null ||
        !replacement.timestamp.isAfter(prior.timestamp)) {
      continue;
    }
    entries[prior.runId] = prior.copyWith(
      supersededByRunId: replacement.runId,
      verificationState:
          '${prior.verificationState}; reconciliado por una ejecución '
          'posterior verificada (${replacement.runId})',
    );
  }
}
