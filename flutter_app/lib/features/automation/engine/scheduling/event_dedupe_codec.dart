/// Modelos internos y códec JSON único para persistir el ledger de deduplicación.
///
/// Elimina la duplicación de serialización/deserialización que existía entre
/// `SharedPrefsEventDedupeStore` y `SqliteEventDedupeStore`.
library;

import 'dart:convert';
import 'event_dedupe_types.dart';

/// Entrada interna del ledger de eventos registrados.
class DedupeEntry {
  DedupeEventState state;
  int atMs;
  String reason;
  final String conversationId;
  final String text;

  DedupeEntry({
    required this.state,
    this.conversationId = '',
    this.text = '',
    required this.atMs,
    String reason = '',
  }) : reason = reason.length <= _maxReason
           ? reason
           : reason.substring(0, _maxReason);

  static const _maxReason = 160;

  Map<String, Object?> toJson() => {
    'st': state.name,
    'cv': conversationId,
    'tx': text,
    'at': atMs,
    if (reason.isNotEmpty) 'rs': reason,
  };
}

/// Eco reciente de una respuesta enviada por conversación.
class OutboundEcho {
  final String text;
  final int atMs;

  const OutboundEcho(this.text, this.atMs);

  Map<String, Object?> toJson() => {'t': text, 'a': atMs};
}

/// Decodifica el JSON persistido hacia los mapas en memoria `events` y `outbound`.
void decodeDedupeSnapshot(
  String raw, {
  required Map<String, DedupeEntry> eventsOut,
  required Map<String, List<OutboundEcho>> outboundOut,
}) {
  if (raw.isEmpty) return;
  final map = (jsonDecode(raw) as Map).cast<String, dynamic>();
  final events = (map['events'] as Map?)?.cast<String, dynamic>() ?? const {};
  for (final e in events.entries) {
    final m = (e.value as Map).cast<String, dynamic>();
    eventsOut[e.key] = DedupeEntry(
      state: DedupeEventState.values.byName(m['st'] as String),
      conversationId: (m['cv'] as String?) ?? '',
      text: (m['tx'] as String?) ?? '',
      atMs: (m['at'] as num?)?.toInt() ?? 0,
      reason: (m['rs'] as String?) ?? '',
    );
  }
  final outbound =
      (map['outbound'] as Map?)?.cast<String, dynamic>() ?? const {};
  for (final o in outbound.entries) {
    final echoes = <OutboundEcho>[];
    for (final item in (o.value as List)) {
      final mm = (item as Map).cast<String, dynamic>();
      echoes.add(
        OutboundEcho(
          (mm['t'] as String?) ?? '',
          (mm['a'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    outboundOut[o.key] = echoes;
  }
}

/// Serializa a JSON el estado actual de `events` y `outbound`.
String encodeDedupeSnapshot({
  required Map<String, DedupeEntry> events,
  required Map<String, List<OutboundEcho>> outbound,
}) {
  return jsonEncode({
    'events': {for (final e in events.entries) e.key: e.value.toJson()},
    'outbound': {
      for (final o in outbound.entries)
        o.key: [for (final e in o.value) e.toJson()],
    },
  });
}
