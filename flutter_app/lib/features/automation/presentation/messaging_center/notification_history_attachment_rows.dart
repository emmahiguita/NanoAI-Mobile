import 'dart:convert';

import '../../domain/incoming_attachment.dart';
import '../../domain/notification_attachment_codec.dart';
import '../../engine/messaging/conversation_memory.dart';
import 'outbound_history_reconciliation.dart';

/// Lee adjuntos persistidos del mensaje exacto y mantiene la paginación cronológica.
List<ConversationMemoryEntry> notificationHistoryAttachmentRows(
  List<Map<String, dynamic>> rows,
  List<ConversationMemoryEntry> fallback,
) {
  final captured = rows.map(_archiveEntry).toList();
  final canonicalMedia =
      <
        (int, ConversationMemoryEntryKind, String, String),
        List<ConversationMemoryEntry>
      >{};
  for (final entry in fallback) {
    if (entry.attachments.isNotEmpty) {
      canonicalMedia.putIfAbsent(_eventKey(entry), () => []).add(entry);
    }
  }
  final matchingCounts =
      <(int, ConversationMemoryEntryKind, String, String), int>{};
  for (final entry in captured) {
    matchingCounts.update(
      _eventKey(entry),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  final entries = OutboundHistoryReconciliation.collapse([
    for (final entry in captured)
      if (entry.attachments.isEmpty &&
          matchingCounts[_eventKey(entry)] == 1 &&
          canonicalMedia[_eventKey(entry)]?.length == 1)
        canonicalMedia[_eventKey(entry)]!.single
      else
        entry,
    for (final entry in fallback)
      if (captured.isEmpty ||
          OutboundHistoryReconciliation.isProvisional(entry.kind))
        entry,
  ]);
  return entries..sort((a, b) {
    final time = b.atMs.compareTo(a.atMs);
    return time != 0 ? time : b.eventId.compareTo(a.eventId);
  });
}

/// Correlaciona archivos canónicos con filas antiguas solo con evidencia unívoca.
(int, ConversationMemoryEntryKind, String, String) _eventKey(
  ConversationMemoryEntry entry,
) => (entry.atMs, entry.kind, entry.sender.trim(), entry.text.trim());

/// Las filas antiguas o dañadas conservan su texto si falta el metadato del archivo.
ConversationMemoryEntry _archiveEntry(Map<String, dynamic> row) =>
    ConversationMemoryEntry(
      eventId: '${row['eventId']}',
      text: '${row['body'] ?? ''}',
      sender: '${row['sender'] ?? ''}',
      atMs: (row['atMs'] as num).toInt(),
      kind: row['isSelf'] == true
          ? ConversationMemoryEntryKind.outboundObservedManual
          : ConversationMemoryEntryKind.inbound,
      attachments: _attachments(row['messageAttachments']),
    );

/// El canal Android entrega JSON, y los registros anteriores carecen del campo.
List<IncomingAttachment> _attachments(Object? raw) {
  if (raw is! String || raw.isEmpty) return const [];
  try {
    return NotificationAttachmentCodec.fromMetadata(jsonDecode(raw));
  } on FormatException {
    return const [];
  }
}
