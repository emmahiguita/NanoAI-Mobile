/// Funciones puras de expiración, detección de reintento y cálculo de cooldown
/// sobre el estado en memoria de [EventDedupeCore].
library;

import 'event_dedupe_codec.dart';
import 'event_dedupe_types.dart';

/// Indica si un timestamp [atMs] ya superó la ventana [ttlMs] respecto a [nowMs].
bool isDedupeExpired(int atMs, int nowMs, int ttlMs) => nowMs - atMs >= ttlMs;

/// Un fallo previo al envío es reintentable solo tras [failedBackoffMs].
bool isRetryableAfterFailure(
  DedupeEntry entry,
  int atMs,
  int failedBackoffMs,
) =>
    entry.state == DedupeEventState.failed &&
    atMs - entry.atMs >= failedBackoffMs;

/// Purga entradas expiradas en `events`, `pendingReplies` y `outbound`.
/// Devuelve `true` si se eliminaron entradas persistidas (`events`).
bool pruneDedupeMaps({
  required Map<String, DedupeEntry> events,
  required Map<String, int> pendingReplies,
  required Map<String, List<OutboundEcho>> outbound,
  required int nowMs,
  required int ttlMs,
  required int pendingReplyTtlMs,
  required int bouncebackMs,
}) {
  var changed = false;
  events.removeWhere((_, e) {
    final gone = isDedupeExpired(e.atMs, nowMs, ttlMs);
    changed = changed || gone;
    return gone;
  });
  pendingReplies.removeWhere((_, at) {
    final gone = isDedupeExpired(at, nowMs, pendingReplyTtlMs);
    changed = changed || gone;
    return gone;
  });
  outbound.removeWhere((_, list) {
    list.removeWhere((e) => isDedupeExpired(e.atMs, nowMs, bouncebackMs));
    return list.isEmpty;
  });
  return changed;
}

/// Último intento de respuesta (en vuelo o terminal) para [conversationId].
int lastReplyAttemptAtMs({
  required Map<String, DedupeEntry> events,
  required Map<String, int> pendingReplies,
  required String conversationId,
}) {
  var last = pendingReplies[conversationId] ?? 0;
  for (final e in events.values) {
    final isAttempt =
        e.state == DedupeEventState.replyVerified ||
        e.state == DedupeEventState.replyDispatched ||
        e.state == DedupeEventState.outcomeUnknown;
    if (isAttempt && e.conversationId == conversationId && e.atMs > last) {
      last = e.atMs;
    }
  }
  return last;
}
