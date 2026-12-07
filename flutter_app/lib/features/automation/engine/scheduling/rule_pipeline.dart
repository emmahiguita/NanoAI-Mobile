/// Orquestador central de la tuberia de automatizacion de WhatsApp (RulePipeline).
///
/// Principios SOLID aplicados:
/// - SRP: Coordinador facade de alto nivel; delega el trabajo pesado a componentes
///   especializados (filtro, cola de admision, ejecutor individual, temporizador).
/// - OCP: Nuevos tipos de triggers o reglas no requieren alterar la orquestacion.
/// - LSP: Respeta contratos estables de eventos y resultados esperados por el sistema.
/// - ISP: Desacopla almacenamiento, deduplicacion y memoria en interfaces puntuales.
/// - DIP: Recibe dependencias por constructor e instancia coordinadores desacoplados.
library;

import 'dart:async';

import '../messaging/conversation_assignment_store.dart';
import '../messaging/conversation_memory.dart';
import '../notifications/notification_object.dart';
import 'burst_history_ingester.dart';
import 'burst_turn_gate.dart';
import 'contact_rate_limiter.dart';
import 'event_dedupe_store.dart';
import 'incoming_draft_assistant.dart';
import 'notification_admission_filter.dart';
import 'notification_admission_queue.dart';
import 'pipeline_memory_recorder.dart';
import 'rule_dispatch_coordinator.dart';
import 'rule_dispatcher.dart';
import 'rule_engine.dart';
import 'rule_registry.dart';
import 'scheduled_tick_coordinator.dart';
import 'self_message_reconciler.dart';
import 'single_notification_processor.dart';
import 'trigger.dart' show TickEvent;
import 'turn_supersede_guard.dart';

/// Tuberia principal de automatizacion y procesamiento reactivo de eventos.
class RulePipeline {
  RulePipeline({
    required RuleRegistry registry,
    required RuleEngine engine,
    required EventDedupeStore dedupe,
    required ConversationMemoryStore memory,
    ConversationAssignmentStore? assignments,
    required RuleDispatcher dispatcher,
    required ContactRateLimiter rateLimiter,
    Future<void>? readiness,
    TurnSupersedeGuard? supersedeGuard,
    bool Function(String sender, String conversationId)? allowsStyleLearning,
    bool Function(NotificationObject notification)? allowsNotification,
    void Function(String conversationId)? onInboundMessage,
    IncomingDraftAssistant? incomingDraftAssistant,
  }) : _readiness = readiness,
       _incomingDraftAssistant = incomingDraftAssistant {
    final filter = NotificationAdmissionFilter(
      registry: registry,
      allowsNotification: allowsNotification,
    );
    final selfReconciler = SelfMessageReconciler(
      dedupe: dedupe,
      memory: memory,
      assignments: assignments,
      allowsStyleLearning: allowsStyleLearning,
    );
    final burstIngester = BurstHistoryIngester(memory: memory);
    final dispatchCoordinator = RuleDispatchCoordinator(
      registry: registry,
      engine: engine,
      dispatcher: dispatcher,
      dedupe: dedupe,
      rateLimiter: rateLimiter,
    );
    final memoryRecorder = PipelineMemoryRecorder(
      memory: memory,
      onInboundMessage: onInboundMessage,
    );

    _filter = filter;
    _tickCoordinator = ScheduledTickCoordinator(
      registry: registry,
      engine: engine,
      dispatcher: dispatcher,
    );
    _admissionQueue = NotificationAdmissionQueue(
      dedupe: dedupe,
      filter: filter,
      selfReconciler: selfReconciler,
      burstIngester: burstIngester,
      assignments: assignments,
      waitReady: _waitReady,
      flushRegistry: registry.flush,
    );
    _singleProcessor = SingleNotificationProcessor(
      registry: registry,
      engine: engine,
      dedupe: dedupe,
      assignments: assignments,
      supersedeGuard: supersedeGuard,
      filter: filter,
      selfReconciler: selfReconciler,
      dispatchCoordinator: dispatchCoordinator,
      memoryRecorder: memoryRecorder,
      waitReady: _waitReady,
    );
  }

  late final NotificationAdmissionFilter _filter;
  late final ScheduledTickCoordinator _tickCoordinator;
  late final NotificationAdmissionQueue _admissionQueue;
  late final SingleNotificationProcessor _singleProcessor;
  final IncomingDraftAssistant? _incomingDraftAssistant;
  Future<void>? _readiness;

  Future<void> _waitReady() async {
    final ready = _readiness;
    if (ready != null) {
      await ready;
      _readiness = null;
    }
  }

  /// P1-NOISE-01: Consulta si un paquete es elegible para automatizacion.
  bool isNotificationEligible(String packageName) =>
      _filter.isNotificationEligible(packageName);

  /// Drena la cola de admisiones y sincroniza almacenamiento.
  Future<void> drain(BurstTurnGate gate) => _admissionQueue.drain(gate);

  /// Ingesta un lote de notificaciones en la cola serializada para rafagas.
  Future<List<List<RuleDispatchResult>>> submitNotifications(
    List<NotificationObject> events,
    BurstTurnGate gate,
  ) =>
      _admissionQueue.submit(
        events: events,
        gate: gate,
        onDispatch: (event) => onNotification(event, preAdmitted: true),
      );

  /// TRIG-01: Procesa pulsos de reloj minuto a minuto para reglas programadas.
  Future<List<RuleDispatchResult>> onTick(TickEvent event) async {
    await _waitReady();
    return _tickCoordinator.handleTick(event);
  }

  /// Procesa una notificacion individual validando deduplicacion y ejecutando reglas.
  /// Si ninguna regla actuo, ofrece un borrador IA opcional (sin enviar nada);
  /// el asistente revalida ecos, estados, contacto y el interruptor del usuario.
  Future<List<RuleDispatchResult>> onNotification(
    NotificationObject notif, {
    bool preAdmitted = false,
  }) async {
    final results = await _singleProcessor.process(
      notif,
      preAdmitted: preAdmitted,
    );
    final handledReplyOrDraft = results.any(
      (r) => r.isReplyAttempt || r.outcome == RuleOutcome.drafted,
    );
    if (!handledReplyOrDraft) {
      await _incomingDraftAssistant?.maybeDraft(
        notif,
        recordInbound: results.isEmpty,
      );
    }
    return results;
  }
}
