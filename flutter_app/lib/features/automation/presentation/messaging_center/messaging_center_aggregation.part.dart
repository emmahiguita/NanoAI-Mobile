part of 'messaging_center_providers.dart';

/// Carga las fuentes locales. WhatsApp Web queda fuera para que cada cambio
/// del DOM no vuelva a consultar SQLite, notificaciones y asignaciones.
final _localHubConversationsProvider =
    FutureProvider<List<ConversationSummaryItem>>((ref) async {
      // Las cuatro fuentes son independientes. Esperarlas en serie hacía que
      // cada refresco Web/notificación sumara todas sus latencias y ocultara
      // la lista completa detrás de un spinner.
      // Captura Ref antes de esperar: un refresco puede desmontar este provider.
      final ownership = ref.watch(conversationOwnershipStoreProvider);
      final targetMode = ref.watch(
        settingsProvider.select((s) => s.waTargetContactsMode),
      );
      final assignments = ref.watch(conversationAssignmentStoreProvider);
      final sources = await Future.wait<List<ConversationSummaryItem>>([
        ref.watch(
          conversationHubListProvider(ConversationAgentId.personal).future,
        ),
        ref.watch(
          conversationHubListProvider(ConversationAgentId.business).future,
        ),
        ref.watch(liveNotificationsProvider.future),
        ref.watch(notificationHistoryConversationsProvider.future),
      ]);
      final personalList = sources[0];
      final businessList = sources[1];
      final liveList = sources[2];
      final notificationHistory = sources[3];
      await Future.wait<void>([ownership.load(), assignments.load()]);

      final merged = MessagingDedupMerger.deduplicateAndSort([
        ...personalList,
        ...businessList,
        ...notificationHistory,
        ...liveList,
      ]);
      // Ser un historial solo de lectura no equivale a una pausa del agente.
      // Lista, menú y detalle consultan la misma autorización persistida.
      return [
        for (final item in merged)
          item.withHumanOwnership(
            ConversationOwnershipPolicy.humanOwns(
              targetContactsMode: targetMode,
              ownership: ConversationOwnershipPolicy.ownershipForConversation(
                store: ownership,
                conversationId: item.conversationId,
                packageName: item.packageName,
                isGroup: item.isGroup,
                aliases: item.conversationAliases,
              ),
            ),
            assignedAgent: messagingAssignedAgent(item, assignments),
          ),
      ];
    });

/// Aplica propiedad IA/Humano y agente asignado a cualquier fila fusionada
/// (local o WhatsApp Web) para mantener una sola fuente de verdad en filtros.
List<ConversationSummaryItem> _applyMessagingOwnership(
  List<ConversationSummaryItem> items, {
  required dynamic ownership,
  required dynamic targetMode,
  required dynamic assignments,
}) => [
  for (final item in items)
    item.withHumanOwnership(
      ConversationOwnershipPolicy.humanOwns(
        targetContactsMode: targetMode,
        ownership: ConversationOwnershipPolicy.ownershipForConversation(
          store: ownership,
          conversationId: item.conversationId,
          packageName: item.packageName,
          isGroup: item.isGroup,
          aliases: item.conversationAliases,
        ),
      ),
      assignedAgent: messagingAssignedAgent(item, assignments),
    ),
];

/// Web no espera al archivo Android. Riverpod descarta los resultados de
/// generaciones anteriores; aquí no se crean suscripciones ni tareas sueltas.
final allHubConversationsProvider = FutureProvider<List<ConversationSummaryItem>>((
  ref,
) {
  final local = ref.watch(_localHubConversationsProvider);
  final web = ref.watch(whatsappWebConversationItemsProvider);
  final ownership = ref.watch(conversationOwnershipStoreProvider);
  final targetMode = ref.watch(
    settingsProvider.select((s) => s.waTargetContactsMode),
  );
  final assignments = ref.watch(conversationAssignmentStoreProvider);
  if (local.hasValue || web.isNotEmpty) {
    final merged = MessagingDedupMerger.deduplicateAndSort([
      ...local.valueOrNull ?? const <ConversationSummaryItem>[],
      ...web,
    ]);
    return _applyMessagingOwnership(
      merged,
      ownership: ownership,
      targetMode: targetMode,
      assignments: assignments,
    );
  }
  // Sin datos aún, conserva el error/carga real en vez de fingir un inbox vacío.
  return ref
      .watch(_localHubConversationsProvider.future)
      .then((rows) {
        final merged = MessagingDedupMerger.deduplicateAndSort([
          ...rows,
          ...web,
        ]);
        return _applyMessagingOwnership(
          merged,
          ownership: ownership,
          targetMode: targetMode,
          assignments: assignments,
        );
      });
});

/// Permite advertir carga parcial sin ocultar los chats Web disponibles.
final localMessagingLoadErrorProvider = Provider<bool>(
  (ref) => ref.watch(_localHubConversationsProvider).hasError,
);
