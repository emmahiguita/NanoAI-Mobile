/// Registrador de memoria conversacional y eventos para la tuberia de reglas.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Extrae la persistencia de estados de memoria, notificaciones reactivas de UI
/// y registro en la bitacora local ([AutomationDbStoreClient]).
library;

import 'dart:async';

import '../messaging/conversation_memory.dart';
import '../messaging/incoming_message.dart';
import '../storage/automation_db_store_client.dart';
import 'event_dedupe_store.dart';
import 'rule_dispatch_result.dart';

/// Encargado de persistir el impacto conversacional de eventos y respuestas.
class PipelineMemoryRecorder {
  PipelineMemoryRecorder({
    required ConversationMemoryStore memory,
    void Function(String conversationId)? onInboundMessage,
  })  : _memory = memory,
        _onInboundMessage = onInboundMessage;

  final ConversationMemoryStore _memory;
  final void Function(String conversationId)? _onInboundMessage;
  static const _echoWindowMs = 180000;

  /// Registra el mensaje entrante y la respuesta saliente en memoria con su estado honesto.
  void recordInboundAndOutbound({
    required IncomingMessage message,
    required String convId,
    required int nowMs,
    required DedupeEventState terminal,
    required bool replyAttempted,
    required String replyText,
    required String replyRuleId,
    required List<RuleDispatchResult> results,
  }) {
    if (convId.isNotEmpty) {
      _memory.appendInbound(message, atMs: nowMs);
      _onInboundMessage?.call(convId);

      if (replyAttempted && replyText.isNotEmpty) {
        final kind = switch (terminal) {
          DedupeEventState.replyVerified =>
            ConversationMemoryEntryKind.outboundVerified,
          DedupeEventState.replyDispatched =>
            ConversationMemoryEntryKind.outboundDispatched,
          DedupeEventState.outcomeUnknown =>
            ConversationMemoryEntryKind.effectUnknown,
          _ => null,
        };
        if (kind != null) {
          _memory.appendOutbound(
            convId,
            replyText,
            kind: kind,
            ruleId: replyRuleId,
            atMs: nowMs,
          );
        }
      }
    }
    logEvent(convId, 'terminal', '${terminal.name} r=${results.length}');
  }

  /// Verifica si una notificacion es un eco reciente de nuestro envio y lo registra.
  void handleBouncebackEcho(String convId, String text, int nowMs) {
    try {
      final memory = _memory.memoryFor(convId);
      final candidate = memory?.entries.lastWhere(
        (e) =>
            e.kind == ConversationMemoryEntryKind.outboundDispatched ||
            e.kind == ConversationMemoryEntryKind.outboundVerified ||
            e.kind == ConversationMemoryEntryKind.effectUnknown,
        orElse: () => memory.entries.last,
      );
      final isRecent = candidate != null &&
          candidate.atMs > 0 &&
          nowMs - candidate.atMs < _echoWindowMs &&
          normalizeDedupeText(candidate.text) == normalizeDedupeText(text);

      if (isRecent) {
        logEvent(convId, 'echo', 'eco local observado del envio reciente');
      }
    } on Object {
      /* Best effort */
    }
  }

  /// Escribe un evento en la bitacora de auditoria local sin bloquear ejecucion.
  void logEvent(String convId, String kind, String detail) {
    unawaited(
      AutomationDbStoreClient.instance.appendPipelineEvent(
        conversationId: convId,
        kind: kind,
        detail: detail,
      ),
    );
  }
}
