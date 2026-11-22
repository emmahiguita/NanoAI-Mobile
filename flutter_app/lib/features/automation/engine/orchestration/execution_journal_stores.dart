/// Implementaciones concretas de [ExecutionJournal] (persistente y en memoria).
library;

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../governance/action_confirmation.dart';
import 'execution_journal_codec.dart';
import 'execution_journal_models.dart';
import 'execution_journal_rules.dart';
import 'execution_journal_transitions.dart';

/// Journal durable respaldado por `SharedPreferences` con cola serializada.
///
/// Todas las mutaciones pasan por [_serialized] para evitar condiciones de
/// carrera entre lecturas/escrituras asíncronas sobre la misma clave JSON.
final class SharedPreferencesExecutionJournal implements ExecutionJournal {
  static Future<void> _storageQueue = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() operation) async {
    final previous = _storageQueue;
    final release = Completer<void>();
    _storageQueue = release.future;
    await previous;
    try {
      return await operation();
    } finally {
      release.complete();
    }
  }

  Map<String, ExecutionJournalEntry> _readAllUnlocked(SharedPreferences prefs) {
    // Expand/migrate sin contracción destructiva: las claves legacy permanecen
    // para rollback, pero dejan de fusionarse una vez que el store v2 existe.
    final current = decodeJournalStore(prefs.getString(kJournalStoreKey));
    return current ?? readLegacyJournalEntries(prefs);
  }

  Future<void> _writeAllUnlocked(
    SharedPreferences prefs,
    Map<String, ExecutionJournalEntry> entries,
  ) async {
    reconcileSupersededByVerified(entries);
    pruneTerminalJournalEntries(entries);
    final persisted = await prefs.setString(
      kJournalStoreKey,
      encodeJournalStore(entries),
    );
    if (!persisted) {
      throw StateError('no fue posible persistir el execution journal');
    }
  }

  @override
  Future<void> save(ExecutionJournalEntry entry) => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = _readAllUnlocked(prefs);
    ensureSafeJournalReplacement(entries[entry.runId], entry);
    entries[entry.runId] = entry;
    await _writeAllUnlocked(prefs, entries);
  });

  @override
  Future<ExecutionJournalEntry?> load(String runId) => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    return _readAllUnlocked(prefs)[runId];
  });

  @override
  Future<List<ExecutionJournalEntry>> all() => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    return List.unmodifiable(_readAllUnlocked(prefs).values);
  });

  @override
  Future<bool> tryBeginIrreversible(
    ExecutionJournalEntry entry, {
    bool allowPreviouslyUncertain = false,
  }) => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = _readAllUnlocked(prefs);
    final began = tryBeginIrreversibleInMap(
      entries,
      entry,
      allowPreviouslyUncertain: allowPreviouslyUncertain,
    );
    if (!began) return false;
    await _writeAllUnlocked(prefs, entries);
    return true;
  });

  @override
  Future<ExecutionJournalEntry?> consumeConfirmation(
    ActionConfirmation confirmation,
  ) => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = _readAllUnlocked(prefs);
    final claimed = consumeConfirmationInMap(entries, confirmation);
    if (claimed == null) return null;
    await _writeAllUnlocked(prefs, entries);
    return claimed;
  });

  @override
  Future<void> recoverInterrupted() => _serialized(() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = _readAllUnlocked(prefs);
    if (!recoverInterruptedInMap(entries)) return;
    await _writeAllUnlocked(prefs, entries);
  });
}

/// Implementación ligera en memoria para ejecuciones efímeras o pruebas aisladas.
final class InMemoryExecutionJournal implements ExecutionJournal {
  final Map<String, ExecutionJournalEntry> _entries = {};

  @override
  Future<void> save(ExecutionJournalEntry entry) async {
    ensureSafeJournalReplacement(_entries[entry.runId], entry);
    _entries[entry.runId] = entry;
    reconcileSupersededByVerified(_entries);
  }

  @override
  Future<ExecutionJournalEntry?> load(String runId) async => _entries[runId];

  @override
  Future<List<ExecutionJournalEntry>> all() async =>
      List.unmodifiable(_entries.values);

  @override
  Future<bool> tryBeginIrreversible(
    ExecutionJournalEntry entry, {
    bool allowPreviouslyUncertain = false,
  }) async => tryBeginIrreversibleInMap(
    _entries,
    entry,
    allowPreviouslyUncertain: allowPreviouslyUncertain,
  );

  @override
  Future<ExecutionJournalEntry?> consumeConfirmation(
    ActionConfirmation confirmation,
  ) async => consumeConfirmationInMap(_entries, confirmation);

  @override
  Future<void> recoverInterrupted() async {
    final changed = recoverInterruptedInMap(
      _entries,
      expiredNote: 'intención expirada antes de iniciar',
      interruptedNote: 'interrumpido',
    );
    if (changed) {
      reconcileSupersededByVerified(_entries);
    }
  }
}
