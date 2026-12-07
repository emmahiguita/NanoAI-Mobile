part of 'notification_draft_writer.dart';

// QUÉ HACE: Deduplica eventos repetidos y encola turnos nuevos por input.
// CÓMO FUNCIONA: Registra solo metadatos, descarta turnos obsoletos y libera la cola.
// POR QUÉ: Evita respuestas cruzadas sin exponer mensajes privados en Logcat.
Future<NotificationDraftResult?> _enqueueNotificationDraft(
  RuntimeNotificationDraftWriter writer,
  NotificationObject notification,
) async {
  ExecutionBudget.current?.check();
  // Un único plazo cubre espera, carga, inferencia y cualquier reformulación.
  // Sin padre, las llamadas sucesivas antes creaban presupuestos nuevos.
  final budget =
      ExecutionBudget.current ?? ExecutionBudget(const Duration(seconds: 180));
  await CloudGenerativeInferenceAdapter.ensureLoaded();
  if (!writer._llmAllowed()) return null;
  final conversationId = resolveConversationIdentity(notification).key.id;
  final flightKey =
      '$conversationId|${RuntimeNotificationDraftWriter._flightFingerprint(notification)}';
  final inFlight = RuntimeNotificationDraftWriter._inFlight[flightKey];
  if (inFlight != null) {
    debugPrint(
      '[draft:flight] HIT conv=${_shortId(conversationId)} '
      'inputChars=${notification.text.length}',
    );
    return inFlight;
  }
  debugPrint(
    '[draft:flight] MISS conv=${_shortId(conversationId)} '
    'inputChars=${notification.text.length}',
  );
  if (RuntimeNotificationDraftWriter._queueDepth >=
      RuntimeNotificationDraftWriter._maxQueueDepth) {
    debugPrint('[draft:queue] full; no generation admitted');
    return null;
  }
  RuntimeNotificationDraftWriter._queueDepth++;
  MessagingMetrics.queueDepth(RuntimeNotificationDraftWriter._queueDepth);
  debugPrint(
    '[draft:queue] depth=${RuntimeNotificationDraftWriter._queueDepth}',
  );

  RuntimeNotificationDraftWriter._latestFlightKeyByConv[conversationId] =
      flightKey;
  final arrivedAt = DateTime.now();
  // En modo nube, serializa solo por `conversationId` y permite hasta 4 chats
  // distintos en paralelo; en modo local mantiene cola global 1 a 1 por RAM/GPU.
  final cloudPort = writer._cloudInferencePort;
  final useCloudPool = cloudPort != null && cloudPort.isConfigured;
  final prevTail = useCloudPool
      ? (RuntimeNotificationDraftWriter._convTails[conversationId] ??
            Future<void>.value())
      : RuntimeNotificationDraftWriter._draftTail;

  final future = prevTail.then(
    (_) => budget.run(() async {
      ExecutionBudget.current?.check();
      if (RuntimeNotificationDraftWriter
              ._latestFlightKeyByConv[conversationId] !=
          flightKey) {
        debugPrint(
          '[draft:coalesce] superseded conv=${_shortId(conversationId)} '
          'inputChars=${notification.text.length}',
        );
        InferenceTelemetry.markSuperseded('');
        return null;
      }
      if (DateTime.now().difference(arrivedAt).inSeconds > 90) {
        debugPrint(
          '[draft:deadline] expired (>90s in queue) conv=${_shortId(conversationId)}',
        );
        return null;
      }
      if (useCloudPool) await _acquireCloudSlot();
      try {
        ExecutionBudget.current?.check();
        return await _buildNotificationDraft(
          writer,
          notification,
          conversationId,
          queuedAtMs: arrivedAt.millisecondsSinceEpoch,
        );
      } finally {
        if (useCloudPool) _releaseCloudSlot();
        await writer._afterDraft?.call();
      }
    }),
  );
  final nextTail = future.then<void>((_) {}, onError: (Object _) {});
  if (useCloudPool) {
    RuntimeNotificationDraftWriter._convTails[conversationId] = nextTail;
  } else {
    RuntimeNotificationDraftWriter._draftTail = nextTail;
  }

  RuntimeNotificationDraftWriter._inFlight[flightKey] = future;
  try {
    return await future;
  } finally {
    RuntimeNotificationDraftWriter._queueDepth--;
    if (identical(
      RuntimeNotificationDraftWriter._inFlight[flightKey],
      future,
    )) {
      RuntimeNotificationDraftWriter._inFlight.remove(flightKey);
    }
    if (RuntimeNotificationDraftWriter._latestFlightKeyByConv[conversationId] ==
        flightKey) {
      RuntimeNotificationDraftWriter._latestFlightKeyByConv.remove(
        conversationId,
      );
    }
    if (useCloudPool &&
        identical(
          RuntimeNotificationDraftWriter._convTails[conversationId],
          nextTail,
        )) {
      RuntimeNotificationDraftWriter._convTails.remove(conversationId);
    }
  }
}

/// Adquiere un cupo del semáforo de concurrencia Cloud (máx. 4 chats en paralelo).
Future<void> _acquireCloudSlot() async {
  while (RuntimeNotificationDraftWriter._cloudInFlight >=
      RuntimeNotificationDraftWriter._maxCloudConcurrency) {
    final waiter = Completer<void>();
    RuntimeNotificationDraftWriter._cloudWaiters.add(waiter);
    await waiter.future;
  }
  RuntimeNotificationDraftWriter._cloudInFlight++;
}

/// Libera un cupo del semáforo Cloud y despierta al siguiente chat en espera.
void _releaseCloudSlot() {
  if (RuntimeNotificationDraftWriter._cloudInFlight > 0) {
    RuntimeNotificationDraftWriter._cloudInFlight--;
  }
  if (RuntimeNotificationDraftWriter._cloudWaiters.isNotEmpty) {
    RuntimeNotificationDraftWriter._cloudWaiters.removeAt(0).complete();
  }
}
