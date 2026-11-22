/// Núcleo puro en memoria de la puerta de idempotencia (`EventDedupeStore`).
///
/// Las subclases concretas únicamente implementan [load] y [writeSnapshot]
/// (principio de inversión de dependencias, DIP).
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'event_dedupe_codec.dart';
import 'event_dedupe_pruner.dart';
import 'event_dedupe_types.dart';

abstract class EventDedupeCore implements EventDedupeStore {
  final int ttlMs;
  final int cooldownMs;
  final int failedBackoffMs;
  final int bouncebackMs;
  final int eventCap;
  final int outboundCap;

  EventDedupeCore({
    this.ttlMs = DedupePolicyDefaults.ttlMs,
    this.cooldownMs = DedupePolicyDefaults.cooldownMs,
    this.failedBackoffMs = DedupePolicyDefaults.failedBackoffMs,
    this.bouncebackMs = DedupePolicyDefaults.bouncebackMs,
    this.eventCap = DedupePolicyDefaults.eventCap,
    this.outboundCap = DedupePolicyDefaults.outboundCap,
  });

  @protected
  final Map<String, DedupeEntry> events = {};
  @protected
  final Map<String, int> pendingReplies = {};
  @protected
  final Map<String, List<OutboundEcho>> outbound = {};

  bool _loaded = false;
  Future<void>? _writeChain;

  /// Persistencia concreta del subtipo; el store en memoria es no-op.
  @protected
  Future<void> writeSnapshot(String jsonPayload);

  /// Indica si este store requiere persistencia en disco tras cada mutación.
  @protected
  bool get persistsToStorage => true;

  @protected
  void finalizeLoad() {
    events.removeWhere((_, entry) => entry.state == DedupeEventState.queued);
    _prune(DateTime.now().millisecondsSinceEpoch);
    _loaded = true;
  }

  void _markDirty() {
    if (!persistsToStorage || !_loaded) return;
    final payload = encodeDedupeSnapshot(events: events, outbound: outbound);
    _writeChain = (_writeChain ?? Future<void>.value())
        .catchError((Object _) {})
        .then((_) => writeSnapshot(payload));
    unawaited(_writeChain!.catchError((Object _) {}));
  }

  @override
  Future<void> flush() async {
    await _writeChain;
  }

  void _prune(int nowMs) {
    final changed = pruneDedupeMaps(
      events: events,
      pendingReplies: pendingReplies,
      outbound: outbound,
      nowMs: nowMs,
      ttlMs: ttlMs,
      pendingReplyTtlMs: DedupePolicyDefaults.pendingReplyTtlMs,
      bouncebackMs: bouncebackMs,
    );
    if (changed) _markDirty();
  }

  bool _isKnownOutbound(String conversationId, String normalizedText) =>
      outbound[conversationId]?.any((e) => e.text == normalizedText) ?? false;

  @override
  bool isKnownOutbound(String conversationId, String text) {
    if (conversationId.isEmpty) return false;
    final normalized = normalizeDedupeText(text);
    if (normalized.isEmpty) return false;
    return _isKnownOutbound(conversationId, normalized);
  }

  @override
  DedupeVerdict reserve(
    String eventId, {
    required String conversationId,
    required String text,
    required int atMs,
    bool eventOnly = false,
  }) {
    _prune(atMs);
    final prior = events[eventId];
    if (prior != null && !isRetryableAfterFailure(prior, atMs, failedBackoffMs)) {
      return DedupeVerdict.duplicate;
    }
    if (prior == null && events.length >= eventCap) {
      throw StateError('Dedupe capacity exhausted; retained idempotency evidence');
    }
    if (conversationId.isNotEmpty) {
      final normalized = normalizeDedupeText(text);
      if (normalized.isNotEmpty && _isKnownOutbound(conversationId, normalized)) {
        events[eventId] = DedupeEntry(
          state: DedupeEventState.ignored,
          conversationId: conversationId,
          text: normalized,
          atMs: atMs,
          reason: 'eco de respuesta propia',
        );
        _markDirty();
        return DedupeVerdict.bounceback;
      }
      if (!eventOnly) {
        final lastAttempt = lastReplyAttemptAtMs(
          events: events,
          pendingReplies: pendingReplies,
          conversationId: conversationId,
        );
        if (lastAttempt > 0 && atMs - lastAttempt < cooldownMs) {
          events[eventId] = DedupeEntry(
            state: DedupeEventState.ignored,
            conversationId: conversationId,
            text: normalized,
            atMs: atMs,
            reason: 'conversación en cooldown de respuesta',
          );
          _markDirty();
          return DedupeVerdict.cooldown;
        }
      }
    }

    events[eventId] = DedupeEntry(
      state: eventOnly ? DedupeEventState.queued : DedupeEventState.reserved,
      conversationId: conversationId,
      text: text,
      atMs: atMs,
    );
    _markDirty();
    return DedupeVerdict.proceed;
  }

  @override
  void markReplyPending(String conversationId, int atMs) {
    if (conversationId.isEmpty) return;
    pendingReplies[conversationId] = atMs;
  }

  @override
  void record(
    String eventId,
    DedupeEventState state, {
    required int atMs,
    String reason = '',
  }) {
    final entry = events[eventId];
    if (entry == null) return;
    entry
      ..state = state
      ..atMs = atMs
      ..reason = reason;
    final pendingAt = pendingReplies[entry.conversationId];
    if (pendingAt != null && pendingAt <= atMs) {
      pendingReplies.remove(entry.conversationId);
    }
    _markDirty();
  }

  @override
  void recordVerifiedOutbound(
    String conversationId,
    String text, {
    required int atMs,
  }) {
    if (conversationId.isEmpty) return;
    final normalized = normalizeDedupeText(text);
    if (normalized.isEmpty) return;
    final list = outbound.putIfAbsent(conversationId, () => []);
    list.removeWhere((e) => isDedupeExpired(e.atMs, atMs, bouncebackMs));
    list.add(OutboundEcho(normalized, atMs));
    if (list.length > outboundCap) {
      list.removeRange(0, list.length - outboundCap);
    }
    _markDirty();
  }
}
