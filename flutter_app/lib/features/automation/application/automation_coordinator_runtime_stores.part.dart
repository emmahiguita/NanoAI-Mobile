part of 'automation_coordinator_provider.dart';

/// Registro de reglas persistentes (T3.1): shared_prefs JSON. La carga es
/// asíncrona (arranque); el pipeline consulta `rules` en memoria.
final ruleRegistryProvider = ChangeNotifierProvider<RuleRegistry>((ref) {
  final registry = RuleRegistry(SharedPrefsRuleStore());
  return registry;
});

/// Puerta de idempotencia de eventos (WA-DEDUPE-03 / T3.6): memoria de
/// eventos vistos + ecos de envíos + cooldown por conversación. Persistente
/// (shared_prefs JSON); la carga es asíncrona (arranque) igual que las reglas.
final eventDedupeStoreProvider = Provider<EventDedupeStore>((ref) {
  final store = SqliteEventDedupeStore();
  return store;
});

/// RATE-01: límite duro de respuestas por conversación (ventana deslizante).
/// Persistente (shared_prefs JSON), misma carga asíncrona que el dedupe.
final contactRateLimiterProvider = Provider<ContactRateLimiter>((ref) {
  final limiter = SqliteContactRateLimiter();
  return limiter;
});

/// WA-PROD-02 — barrera global de hidratación: futuro único que espera la
/// carga completa de los stores críticos (reglas, dedupe, memoria) +
/// settings. RulePipeline la espera antes del primer evento/tick y el
/// runtime headless antes de drenar el inbox — la ventana de decisión
/// pre-hidratación queda cerrada para CUALQUIER consumidor del grafo.
/// (El rate limiter no entra: se auto-hidrata dentro de allowReply antes de
/// decidir — mismo patrón que su impl de prefs.)
final automationStoresHydratedProvider = Provider<Future<void>>((ref) async {
  await ref.read(settingsProvider.notifier).init();
  // CONVERSATION-SCOPE-01 — la asignación debe existir antes de hidratar la
  // memoria: el mismo conversationId se resuelve a scopes distintos por agente.
  await ref.read(conversationAssignmentStoreProvider).load();
  await Future.wait([
    ref.read(ruleRegistryProvider).load(),
    ref.read(eventDedupeStoreProvider).load(),
    ref.read(conversationMemoryStoreProvider).load(),
    ref.read(businessFactsNotifierProvider.notifier).ready,
    ref.read(toneProfileNotifierProvider.notifier).ready,
    ref.read(businessToneProfileNotifierProvider.notifier).ready,
    ref.read(conversationStateNotifierProvider.notifier).ready,
    // PERSONA-STORAGE-04 — ownership hidratado antes de decidir.
    ref.read(conversationOwnershipStoreProvider).load(),
    // PERSONA-COMPOSE-08 — perfil del dueño + relaciones en cache antes de
    // que el writer arme bloques <DATOS DE LA PERSONA>.
    ref.read(personaContextProvider).load(),
    // WA-DRAFT-01 — bandeja de borradores hidratada y reconciliada antes del primer evento.
    ref.read(pendingReplyStoreProvider).init(),
  ]);
  final settings = ref.read(settingsProvider);
  final reg = ref.read(ruleRegistryProvider);
  // La regla comercial requiere activación en Canales y conserva su pausa.
  if (settings.waAutonomyMode != 'off' || settings.waStyleEnabled) {
    if (!reg.isWhatsAppRuleActive('com.whatsapp')) {
      reg.seedWhatsAppRule('com.whatsapp');
    }
  }
});

/// WA-CONV-03 — versión por conversación (instancia única del engine): el
/// BurstTurnGate la incrementa por cada inbound, el RulePipeline también en
/// rutas sin gate y el RuleDispatcher captura/verifica antes del envío.
final turnSupersedeGuardProvider = Provider<TurnSupersedeGuard>((ref) {
  final guard = TurnSupersedeGuard();
  ref.onDispose(guard.invalidateAll);
  return guard;
});

/// PERSONA-HANDOFF-03 + PERSONA-STORAGE-04 — ownership por conversación
/// durable: cache en memoria + sección "ownership" de SQLite (hidratada por
/// la barrera global antes del primer evento del pipeline).
final conversationOwnershipStoreProvider =
    Provider<SqliteConversationOwnershipStore>((ref) {
      return SqliteConversationOwnershipStore();
    });
