/// Procesador de notificaciones individuales para despacho determinista de reglas.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Extrae el procesamiento detallado de una notificacion aislada ([onNotification]):
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../messaging/conversation_assignment_store.dart';
import '../messaging/conversation_key.dart';
import '../messaging/incoming_message.dart';
import '../notifications/notification_object.dart';
import 'event_dedupe_store.dart';
import 'notification_admission_filter.dart';
import 'notification_event_adapter.dart';
import 'pipeline_memory_recorder.dart';
import 'rule_dispatch_coordinator.dart';
import 'rule_dispatch_result.dart';
import 'rule_dispatch_terminal_mapper.dart';
import 'rule_engine.dart';
import 'rule_registry.dart';
import 'scheduled_rule.dart';
import 'self_message_reconciler.dart';
import 'turn_supersede_guard.dart';

/// Ejecutor de flujo individual para notificaciones de mensajeria.
class SingleNotificationProcessor {
  SingleNotificationProcessor({
    required this.registry,
    required this.engine,
    required this.dedupe,
    this.assignments,
    this.supersedeGuard,
    required this.filter,
    required this.selfReconciler,
    required this.dispatchCoordinator,
    required this.memoryRecorder,
    required this.waitReady,
  });

  final RuleRegistry registry;
  final RuleEngine engine;
  final EventDedupeStore dedupe;
  final ConversationAssignmentStore? assignments;
  final TurnSupersedeGuard? supersedeGuard;
  final NotificationAdmissionFilter filter;
  final SelfMessageReconciler selfReconciler;
  final RuleDispatchCoordinator dispatchCoordinator;
  final PipelineMemoryRecorder memoryRecorder;
  final Future<void> Function() waitReady;

  /// Procesa una notificacion individual validando deduplicacion y ejecutando reglas.
  Future<List<RuleDispatchResult>> process(
    NotificationObject notif, {
    bool preAdmitted = false,
  }) async {
    final admittedVer = preAdmitted
        ? supersedeGuard?.versionOf(resolveConversationIdentity(notif).key.id)
        : null;
    await waitReady();
    if (registry.rules.isEmpty && notif.packageName.toLowerCase().contains('whatsapp')) {
      registry.seedWhatsAppRule(notif.packageName);
    }
    if (filter.shouldDropAsNoise(notif)) {
      debugPrint('[noise] pkg=${notif.packageName} descartado: sin regla');
      return const [];
    }

    final message = IncomingMessage.fromNotification(notif);
    await assignments?.ensureAssignment(message.conversation.key);
    final convId = message.conversation.key.id;

    if (selfReconciler.isSelfMessage(notif, convId)) {
      await selfReconciler.reconcile(notif, enableLearning: false);
      return const [];
    }

    memoryRecorder.logEvent(convId, 'received', 'pkg=${notif.packageName}');

    final event = const NotificationEventAdapter().fromNotification(notif);
    var matched = engine.match(registry.rules, event);
    if (matched.isEmpty && notif.packageName.toLowerCase().contains('whatsapp')) {
      registry.seedWhatsAppRule(notif.packageName);
      matched = engine.match(registry.rules, event);
    }
    debugPrint(
      '[rules] cargadas=${registry.rules.length} '
      'matcheadas=${matched.length} (${event.packageName}/${event.sender})',
    );
    if (matched.isEmpty) return const [];

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (preAdmitted && dedupe.isKnownOutbound(convId, message.text)) {
      debugPrint('[dedupe] bounceback echo dropped in onNotification');
      return const [];
    }

    final verdict = preAdmitted
        ? DedupeVerdict.proceed
        : dedupe.reserve(
            message.eventId,
            conversationId: convId,
            text: message.text,
            atMs: nowMs,
          );

    debugPrint('[rules] verdict=${verdict.name} evt=${message.eventId}');
    if (verdict != DedupeVerdict.proceed) {
      if (verdict == DedupeVerdict.bounceback) {
        memoryRecorder.handleBouncebackEcho(convId, message.text, nowMs);
      }
      return const [];
    }

    try {
      await dedupe.flush();
    } on Object catch (e) {
      debugPrint('[rules] flush dedupe fallo: $e');
      rethrow;
    }

    if (!preAdmitted) supersedeGuard?.bump(convId);

    return _executeMatchedRules(
      matched: matched,
      notif: notif,
      message: message,
      convId: convId,
      nowMs: nowMs,
      admittedVersion: admittedVer,
    );
  }

  /// Ejecuta las reglas coincidentes y actualiza memoria y registro.
  Future<List<RuleDispatchResult>> _executeMatchedRules({
    required List<ScheduledRule> matched,
    required NotificationObject notif,
    required IncomingMessage message,
    required String convId,
    required int nowMs,
    required int? admittedVersion,
  }) async {
    final results = <RuleDispatchResult>[];
    var replyAttempted = false;
    var replyText = '';
    var replyRuleId = '';

    for (final rule in matched) {
      final r = await dispatchCoordinator.dispatchOne(
        rule,
        notif,
        message.conversation.key,
        convId,
        nowMs,
        replyAttempted: replyAttempted,
        conversationVersion: admittedVersion,
      );
      results.add(r);
      replyAttempted = replyAttempted ||
          r.isReplyAttempt ||
          rule.action == RuleAction.reply;

      if (r.isReplyAttempt) {
        final sent = r.dispatchedText.isNotEmpty ? r.dispatchedText : rule.message;
        dedupe.recordVerifiedOutbound(convId, sent, atMs: nowMs);
        replyText = sent;
        replyRuleId = rule.id;
      }

      if (r.isReplyAttempt ||
          r.outcome == RuleOutcome.notified ||
          r.outcome == RuleOutcome.mediaLaunched) {
        registry.markFired(rule.id, DateTime.now(), outcome: r.outcome.name);
      }
    }

    final terminal = RuleDispatchTerminalMapper.calculateTerminalState(results);
    dedupe.record(
      message.eventId,
      terminal,
      atMs: nowMs,
      reason: RuleDispatchTerminalMapper.calculateTerminalReason(results),
    );

    memoryRecorder.recordInboundAndOutbound(
      message: message,
      convId: convId,
      nowMs: nowMs,
      terminal: terminal,
      replyAttempted: replyAttempted,
      replyText: replyText,
      replyRuleId: replyRuleId,
      results: results,
    );

    return results;
  }
}
