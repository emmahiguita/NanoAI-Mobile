/// Serialización, migración legacy y poda de entradas terminales del journal.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'execution_journal_models.dart';

const String kJournalStoreKey = 'nano.executionJournal.store.v2';
const String _legacyIndexKey = 'nano.executionJournal.index.v1';
const String _legacyEntryPrefix = 'nano.executionJournal.entry.v1.';
const int _maxTerminalEntries = 128;

/// Decodifica el almacén v2 tolerando entradas individuales corruptas.
Map<String, ExecutionJournalEntry>? decodeJournalStore(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final entries = <String, ExecutionJournalEntry>{};
    for (final item in decoded.entries) {
      if (item.value is! Map) continue;
      try {
        final entry = ExecutionJournalEntry.fromJson(
          (item.value as Map).map((key, value) => MapEntry('$key', value)),
        );
        entries[entry.runId] = entry;
      } on Object {
        // Una entrada corrupta no invalida las demás transacciones.
      }
    }
    return entries;
  } on Object {
    return null;
  }
}

/// Lee entradas del formato v1 únicamente cuando el store v2 aún no existe.
Map<String, ExecutionJournalEntry> readLegacyJournalEntries(
  SharedPreferences prefs,
) {
  final entries = <String, ExecutionJournalEntry>{};
  final ids = prefs.getStringList(_legacyIndexKey) ?? const <String>[];
  for (final id in ids) {
    final raw = prefs.getString('$_legacyEntryPrefix$id');
    if (raw == null) continue;
    try {
      final entry = ExecutionJournalEntry.fromJson(
        (jsonDecode(raw) as Map).map((key, value) => MapEntry('$key', value)),
      );
      entries[entry.runId] = entry;
    } on Object {
      // Compatibilidad: ignorar únicamente la entrada legacy corrupta.
    }
  }
  return entries;
}

/// Conserva las [_maxTerminalEntries] entradas terminales más recientes.
void pruneTerminalJournalEntries(Map<String, ExecutionJournalEntry> entries) {
  final terminal =
      entries.values
          .where(
            (entry) =>
                entry.status == ExecutionJournalStatus.verified ||
                entry.status == ExecutionJournalStatus.failed ||
                entry.status == ExecutionJournalStatus.cancelled ||
                entry.supersededByRunId != null,
          )
          .toList(growable: false)
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  for (final entry in terminal.skip(_maxTerminalEntries)) {
    entries.remove(entry.runId);
  }
}

/// Serializa todo el mapa de entradas a JSON listo para persistir.
String encodeJournalStore(Map<String, ExecutionJournalEntry> entries) =>
    jsonEncode({
      for (final entry in entries.entries) entry.key: entry.value.toJson(),
    });
