part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Redacción contextual de respuestas a notificaciones (WA-AGENT-09).
// ---------------------------------------------------------------------------

/// Redacción contextual para respuestas a notificaciones y reglas reply dinámicas.
/// Lee en vivo el contenido real, historial factual, hechos de negocio y tono.
final notificationDraftSourceProvider = Provider<NotificationDraftSource>((
  ref,
) {
  final engine = ref.read(runtimeEngineProvider.notifier);
  final resolver = ref.watch(automationModelResolverProvider);
  return RuntimeNotificationDraftWriter(
    liveContext: RuntimePersonalLiveContext(
      allowDeclaredAgenda: true,
      ownerFactsFor: () async =>
          ref.read(personaContextProvider).ownerFactsSnapshot,
    ),
    client: engine.client,
    afterDraft: () => engine.mnn.trimMemoryForExternalDispatch(),
    llmAllowed: () {
      final res = resolver.resolveFor(AutomationModelRole.draftWriter);
      if (res.mode == AutomationModelMode.deterministicOnly) return false;
      return res.llmAllowed || CloudGenerativeInferenceAdapter().isConfigured;
    },
    ensureReady: (p) => engine.ensureReady(modelPath: p),
    modelPath: () =>
        resolver.resolveFor(AutomationModelRole.draftWriter).modelPath,
    styleEnabled: () => ref.read(settingsProvider).waStyleEnabled,
    styleText: () => ref.read(settingsProvider).waStyleText,
    businessBlock: (text) => selectFactsForMessage(
      text,
      ref.read(businessFactsNotifierProvider),
    ).render(),
    toneBlock: () =>
        ref.read(businessToneProfileNotifierProvider).renderBlock(),
    clientContextFor: (conversationId, text) {
      final facts = ref.read(businessFactsNotifierProvider);
      final entry = ref.read(conversationStateNotifierProvider)[conversationId];
      final signals = contextSignalsFor(text, facts);
      final block = clientContextBlockForTurn(
        entry: entry,
        messageText: text,
        facts: facts,
      );
      debugPrint(
        '[ctx:gate] conv=${_shortId(conversationId)} '
        'current="${_oneLine(text)}" greeting=${isPureGreeting(text)} '
        'reference=${signals.reference} dependent=${signals.dependent} '
        'explicitProduct=${signals.explicitProduct} '
        'clientContext=${block.isNotEmpty}',
      );
      return block;
    },
    personaBlock: (conversationId, text, sender, role) => ref
        .read(personaContextProvider)
        .personaBlockFor(
          text,
          sender,
          conversationId: conversationId,
          role: role,
        ),
    externalResponseLearner:
        ExternalResponseExperienceLearningService.instance.observe,
    externalResponseLearningAllowed: (conversationId, sender) => ref
        .read(personaContextProvider)
        .allowsStyleLearningFor(sender, conversationId: conversationId),
    routeFor: (conversationId, text, sender, [packageName]) {
      final facts = ref.read(businessFactsNotifierProvider);
      final entry = ref.read(conversationStateNotifierProvider)[conversationId];
      final hasActiveProduct =
          entry != null &&
          entry.product != null &&
          entry.topicStatus == 'active';
      final hasPendingQuestion =
          entry != null && entry.pendingQuestion.isNotEmpty;
      final persona = ref.read(personaContextProvider);
      return routeConversationAgent(
        messageText: text,
        facts: facts,
        hasRelationship: persona.hasRelationshipFor(
          sender,
          conversationId: conversationId,
        ),
        hasActiveProduct: hasActiveProduct,
        ownerName: persona.ownerName,
        hasPendingQuestion: hasPendingQuestion,
        isBusinessChannel: packageName == MessagingPackage.whatsappBusiness,
      );
    },
    agentFor: (conversationId, _) => ref
        .read(conversationAssignmentStoreProvider)
        .agentForConversationId(conversationId),
    memory: ref.watch(conversationMemoryStoreProvider),
  ).call;
});

String _shortId(String id) => id.length <= 8 ? id : id.substring(0, 8);

String _oneLine(String text) {
  final single = text.replaceAll('\n', ' ').trim();
  return single.length <= 40 ? single : single.substring(0, 40);
}
