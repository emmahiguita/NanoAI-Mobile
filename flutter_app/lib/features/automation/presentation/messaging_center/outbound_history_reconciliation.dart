import '../../engine/messaging/conversation_memory.dart';
import 'local_attachment_history.dart';

/// Reconcilia copias de despacho y observaci?n dentro de un chat ya resuelto.
abstract final class OutboundHistoryReconciliation {
  static const _echoWindowMs = 30000;

  /// Oculta solo copias provisionales con una correspondencia uno a uno.
  static List<ConversationMemoryEntry> collapse(
    List<ConversationMemoryEntry> entries,
  ) {
    final observedByText = <String, List<int>>{};
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final text = entry.text.trim();
      if (entry.atMs > 0 && text.isNotEmpty && _isObserved(entry.kind)) {
        observedByText.putIfAbsent(text, () => []).add(i);
      }
    }

    final uniqueMatches = <int, int>{};
    final claims = <int, int>{};
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry.atMs <= 0 || !isProvisional(entry.kind)) continue;
      final candidates = observedByText[entry.text.trim()];
      if (candidates == null) continue;
      int? only;
      var count = 0;
      for (final index in candidates) {
        if ((entries[index].atMs - entry.atMs).abs() > _echoWindowMs) continue;
        claims.update(index, (total) => total + 1, ifAbsent: () => 1);
        only = index;
        count++;
      }
      if (count == 1) uniqueMatches[i] = only!;
    }

    return [
      for (var i = 0; i < entries.length; i++)
        if (!LocalAttachmentHistory.isLegacyOpening(entries[i]) &&
            claims[uniqueMatches[i]] != 1)
          entries[i],
    ];
  }

  /// Identifica despachos que todav?a pueden aparecer como eco del proveedor.
  static bool isProvisional(ConversationMemoryEntryKind kind) =>
      kind == ConversationMemoryEntryKind.outboundDispatched ||
      kind == ConversationMemoryEntryKind.effectUnknown;

  /// Solo una evidencia saliente puede sustituir a un despacho provisional.
  static bool _isObserved(ConversationMemoryEntryKind kind) =>
      kind == ConversationMemoryEntryKind.outboundObservedManual ||
      kind == ConversationMemoryEntryKind.outboundVerified;
}
