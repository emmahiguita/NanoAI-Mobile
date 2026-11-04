/// Cola de admision serializada y agregador de turnos para notificaciones.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Gestiona la serializacion de admisiones concurrentes (`_admissionTail`) y
/// el control de concurrencia (`_pendingAdmissions`) sin bloquear el flujo principal.
///
/// Diseno WA-BURST-INGRESS:
/// Admite eventos en cola fifo segura, filtra ruido y ecos antes de la rafaga,
/// reserva idempotencia preliminar y somete el turno al [BurstTurnGate].
library;

import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;

import '../messaging/conversation_assignment_store.dart';
import '../messaging/conversation_key.dart';
import '../messaging/incoming_message.dart';
import '../notifications/notification_object.dart';
import 'burst_history_ingester.dart';
import 'burst_turn_gate.dart';
import 'event_dedupe_store.dart';
import 'messaging_metrics.dart';
import 'notification_admission_filter.dart';
import 'rule_dispatch_result.dart';
import 'rule_dispatch_terminal_mapper.dart';
import 'self_message_reconciler.dart';

/// Cola de admision para ingesta segura y agregacion de rafagas.
class NotificationAdmissionQueue {
  NotificationAdmissionQueue({
    required this.dedupe,
    required this.filter,
    required this.selfReconciler,
    required this.burstIngester,
    this.assignments,
    required this.waitReady,
    required this.flushRegistry,
  });

  final EventDedupeStore dedupe;
  final NotificationAdmissionFilter filter;
  final SelfMessageReconciler selfReconciler;
  final BurstHistoryIngester burstIngester;
  final ConversationAssignmentStore? assignments;
  final Future<void> Function() waitReady;
  final Future<void> Function() flushRegistry;

  Future<void> _admissionTail = Future<void>.value();
  int _pendingAdmissions = 0;

  /// Drena la cola de admisiones en curso y sincroniza el store de deduplicacion.
  Future<void> drain(BurstTurnGate gate) async {
    await _admissionTail;
    await gate.drain();
    await dedupe.flush();
  }

  /// Somete una lista de notificaciones a la cola de admision serializada.
  Future<List<List<RuleDispatchResult>>> submit({
    required List<NotificationObject> events,
    required BurstTurnGate gate,
    required Future<List<RuleDispatchResult>> Function(NotificationObject)
        onDispatch,
  }) {
    if (_pendingAdmissions >= 64) {
      return Future.error(
        StateError('Notification admission capacity exceeded'),
      );
    }
    _pendingAdmissions++;
    final done = Completer<List<List<RuleDispatchResult>>>();

    // Proteccion anti-cuello de botella: catchError evita que un fallo rompa la cadena.
    _admissionTail = _admissionTail.catchError((_) {}).then((_) async {
      final accepted = <NotificationObject>[];
      try {
        await waitReady();
        await flushRegistry();

        for (final event in events) {
          MessagingMetrics.increment('notificationsObserved');
          if (filter.shouldDropAsNoise(event)) continue;

          final convId = resolveConversationIdentity(event).key.id;
          if (selfReconciler.isSelfMessage(event, convId)) {
            await selfReconciler.reconcile(event, enableLearning: true);
            continue;
          }

          if (filter.isOwnEchoSender(event)) {
            MessagingMetrics.increment('noiseDropped');
            debugPrint('[noise] pkg=${event.packageName} pre-burst');
            continue;
          }

          MessagingMetrics.increment('notificationsEligible');
          final message = IncomingMessage.fromNotification(event);
          await assignments?.ensureAssignment(message.conversation.key);

          final verdict = dedupe.reserve(
            message.eventId,
            conversationId: message.conversation.key.id,
            text: message.text,
            eventOnly: true,
            atMs: DateTime.now().millisecondsSinceEpoch,
          );
          if (verdict != DedupeVerdict.proceed) {
            MessagingMetrics.increment('duplicatesDropped');
            debugPrint('[dedupe] duplicate pre-burst evt=${message.eventId}');
            continue;
          }
          accepted.add(event);
        }

        MessagingMetrics.emit();
        await dedupe.flush();

        try {
          gate.ensureCapacity(accepted);
        } catch (_) {
          for (final event in accepted) {
            dedupe.record(
              IncomingMessage.fromNotification(event).eventId,
              DedupeEventState.failed,
              atMs: DateTime.now().millisecondsSinceEpoch,
              reason: 'Burst capacity exceeded before dispatch',
            );
          }
          await dedupe.flush();
          rethrow;
        }

        final turn = gate.submitAll(
          accepted,
          onDispatch,
          beforeTurn: (members) async {
            for (final member in members) {
              dedupe.reserve(
                IncomingMessage.fromNotification(member).eventId,
                conversationId: resolveConversationIdentity(member).key.id,
                text: member.text,
                atMs: DateTime.now().millisecondsSinceEpoch,
              );
            }
            burstIngester.ingestHistoryAndObligations(members);
            await dedupe.flush();
          },
        );

        unawaited(() async {
          try {
            final results = await turn;
            for (var i = 0; i < accepted.length; i++) {
              dedupe.record(
                IncomingMessage.fromNotification(accepted[i]).eventId,
                RuleDispatchTerminalMapper.calculateTerminalState(results[i]),
                atMs: DateTime.now().millisecondsSinceEpoch,
                reason: RuleDispatchTerminalMapper.calculateTerminalReason(
                  results[i],
                ),
              );
            }
            await dedupe.flush();
            done.complete(results);
          } on Object catch (error, stack) {
            done.completeError(error, stack);
          }
        }());
      } on Object catch (error, stack) {
        for (final event in accepted) {
          dedupe.record(
            IncomingMessage.fromNotification(event).eventId,
            DedupeEventState.failed,
            atMs: DateTime.now().millisecondsSinceEpoch,
            reason: 'Admission failed before execution',
          );
        }
        try {
          await dedupe.flush();
        } catch (_) {}
        done.completeError(error, stack);
      } finally {
        _pendingAdmissions--;
      }
    });

    return done.future;
  }
}
