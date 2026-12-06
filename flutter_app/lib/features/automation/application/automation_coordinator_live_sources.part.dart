part of 'automation_coordinator_provider.dart';

/// WA-TURN-01 — puerta de ráfagas por conversación (una por engine): agrupa
/// mensajes de la misma conversación en un único turno y serializa los
/// turnos por chat. La usa el router de eventos vivos Y el drenado headless.
final burstTurnGateProvider = Provider<BurstTurnGate>((ref) {
  final gate = BurstTurnGate(
    // Cadencia humana: espera ~1.8s tras el último fragmento (máx 5.5s) para
    // agrupar ráfagas de 2-3 mensajes seguidos sin disparar inferencias prematuras.
    settle: const Duration(milliseconds: 1800),
    maxWait: const Duration(milliseconds: 5500),
    // LOOP-2 — sombra durable metadata-first: un kill durante la ventana de
    // asentamiento no pierde la identidad de la ráfaga (sin texto).
    durability: ref.read(burstShadowStoreProvider),
    // WA-CONV-03: cada mensaje REAL (incluido el que llega mientras un turno
    // corre) incrementa la versión → supersede del draft en curso.
    onInbound: (conversationId) =>
        ref.read(turnSupersedeGuardProvider).bump(conversationId),
    // WA-STATE-01 + Ronda 3: al terminar un turno agregado, registrar el
    // turno completo: producto consultado, pregunta pendiente del reply y
    // cierre de tema (recordTurn filtra determinista lo que no aplica).
    onTurnComplete: (conversationId, aggregated, {dispatchedText = ''}) async {
      if (conversationId.isEmpty) return;
      final text = aggregated.messageText.isNotEmpty
          ? aggregated.messageText
          : aggregated.text;
      await ref
          .read(conversationStateNotifierProvider.notifier)
          .recordTurn(
            conversationId: conversationId,
            userText: text,
            nanoReply: dispatchedText,
            facts: ref.read(businessFactsNotifierProvider),
            // CONV-STATE-03 — corrección/rechazo invalida el recuerdo de
            // producto y el tema activo (misma señal determinista del router).
            correction: isCorrectionMessage(text),
          );
    },
  );
  ref.onDispose(gate.dispose);
  return gate;
});

/// LOOP-2 — sombra durable de ráfagas en ventana (metadata-first, sin texto).
/// Reutiliza el MISMO AutomationDbStoreClient que inbox/reglas/dedupe.
final burstShadowStoreProvider = Provider<BurstShadowStore>((ref) {
  return BurstShadowStore(db: AutomationDbStoreClient.instance);
});

/// Router de eventos en vivo de notificación (T3.2): EventChannel nativo →
/// BurstTurnGate (agregación por conversación) → RulePipeline. Arranca al
/// leerse por primera vez (escucha de por vida).
final notificationEventRouterProvider = Provider<NotificationEventRouter>((
  ref,
) {
  // QUÉ: crea un único router por contenedor, aunque cambien settings/memoria.
  // CÓMO: lee dependencias estables sin suscribirse a sus reconstrucciones.
  // POR QUÉ: recrearlo repetía el snapshot Android y duplicaba trabajo/métricas.
  final router = NotificationEventRouter(
    pipeline: ref.read(rulePipelineProvider),
    gate: ref.read(burstTurnGateProvider),
  )..start();
  ref.onDispose(router.stop);
  return router;
});

/// TRIG-01 — ticker de reloj en-app: productor real de TickEvent para reglas
/// de hora (TimeTrigger). Arranca al leerse (dashboard lo mantiene vivo igual
/// que el router) y alimenta el MISMO pipeline que las notificaciones.
final timeTickSchedulerProvider = Provider<TimeTickScheduler>((ref) {
  final scheduler = TimeTickScheduler(
    onMinute: (event) async {
      ref.read(nanoBackgroundMissionRunnerProvider).onMinuteTick(event.now);
      await ref.read(rulePipelineProvider).onTick(event);
    },
  )..start();
  ref.onDispose(scheduler.stop);
  return scheduler;
});

/// WA-DRAFT-INBOX-01 — almacén durable de borradores para aprobación (Modo Sugerencias).
final pendingReplyStoreProvider = Provider<PendingReplyStore>((ref) {
  return PendingReplyStore(dbClient: AutomationDbStoreClient.instance);
});

final pendingRepliesProvider = FutureProvider.autoDispose<List<PendingReply>>((
  ref,
) async {
  final store = ref.watch(pendingReplyStoreProvider);
  return store.allPending();
});

/// A15 — Servicio de aprendizaje asistido para componentes no resueltos.
final assistedLearningServiceProvider = Provider<AssistedLearningService>((
  ref,
) {
  return AssistedLearningService();
});
