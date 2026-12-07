import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/features/automation/engine/agent_dependencies.dart';
import 'package:nanoai/features/automation/engine/messaging/conversation_hub_providers.dart'
    show conversationHubVersionProvider;
import 'package:nanoai/features/automation/engine/messaging/conversation_key.dart'
    show resolveConversationIdentity;
import 'package:nanoai/features/automation/engine/messaging/messaging_package.dart';
import 'package:nanoai/features/automation/engine/notifications/notification_draft_preference.dart';
import 'package:nanoai/features/automation/engine/notifications/notification_object.dart';
import 'package:nanoai/features/automation/engine/platform/whatsapp_media_share.dart';
import 'package:nanoai/features/automation/engine/scheduling/incoming_draft_assistant.dart';
import 'package:nanoai/features/automation/engine/scheduling/rule_dispatcher.dart';
import 'package:nanoai/features/automation/engine/scheduling/rule_engine.dart';
import 'package:nanoai/features/automation/engine/scheduling/rule_pipeline.dart';
import 'package:nanoai/features/automation/personal_agent/application/conversation_ownership_policy.dart';
import 'package:nanoai/features/automation/personal_agent/application/persona_context.dart';
import 'package:nanoai/features/automation/personal_agent/domain/conversation_owner.dart';

import '../domain/automation_goal.dart' show AutomationOptions;
import 'automation_coordinator_provider.dart';
import 'bot/bot_studio_providers.dart'
    show botAgentDispatcherProvider, botRepositoryProvider;
import 'conversation_decision_context_builder.dart';
import '../engine/bot/bot_channel_reply_composer.dart';

/// QUÉ HACE: Ensambla el `RulePipeline` principal (notificación → dedupe → match
/// → dispatch) y el asistente opcional de borradores IA al recibir mensajes.
/// CÓMO FUNCIONA: Inyecta stores singletons con `ref.read` para que el pipeline
/// retenido por `NotificationEventRouter` conserve un `Ref` válido toda la sesión.
/// POR QUÉ EXISTE: Separa el ensamblado del pipeline del compositor y el router
/// de tools, manteniendo ambos archivos por debajo de 200 líneas.
final rulePipelineProvider = Provider<RulePipeline>((ref) {
  return RulePipeline(
    registry: ref.read(ruleRegistryProvider),
    engine: const RuleEngine(),
    dedupe: ref.read(eventDedupeStoreProvider),
    memory: ref.read(conversationMemoryStoreProvider),
    assignments: ref.read(conversationAssignmentStoreProvider),
    rateLimiter: ref.read(contactRateLimiterProvider),
    readiness: ref.read(automationStoresHydratedProvider),
    supersedeGuard: ref.read(turnSupersedeGuardProvider),
    allowsNotification: (notification) =>
        _allowsNotification(ref, notification),
    allowsStyleLearning: (sender, conversationId) => ref
        .read(personaContextProvider)
        .allowsStyleLearningFor(sender, conversationId: conversationId),
    onInboundMessage: (_) {
      final notifier = ref.read(conversationHubVersionProvider.notifier);
      notifier.state = notifier.state + 1;
    },
    // Borrador IA real (sin envío) cuando ninguna regla atendió el mensaje;
    // solo corre si el usuario activó el interruptor en Ajustes.
    incomingDraftAssistant: IncomingDraftAssistant(
      composer: ref.read(conversationReplyComposerProvider),
      store: ref.read(pendingReplyStoreProvider),
      enabled: NotificationDraftPreference.isEnabled,
      memory: ref.read(conversationMemoryStoreProvider),
      onInboundMessage: (_) {
        final notifier = ref.read(conversationHubVersionProvider.notifier);
        notifier.state = notifier.state + 1;
      },
      decisionContext: (notif) => buildConversationDecisionContext(ref, notif),
      allowsNotification: (notification) =>
          _allowsNotification(ref, notification),
    ),
    dispatcher: RuleDispatcher(
      (goal, {AutomationOptions? options}) =>
          ref.read(automationCoordinatorProvider).execute(goal, options: options),
      composer: BotChannelReplyComposer(
        delegate: ref.read(conversationReplyComposerProvider),
        repository: ref.read(botRepositoryProvider),
        dispatcherProvider: () => ref.read(botAgentDispatcherProvider),
      ),
      supersedeGuard: ref.read(turnSupersedeGuardProvider),
      replyDelay: () =>
          Duration(seconds: ref.read(settingsProvider).waReplyDelaySeconds),
      pendingReplyStore: ref.read(pendingReplyStoreProvider),
      decisionContext: (notif) => buildConversationDecisionContext(ref, notif),
      notifyLocal: (title, body) =>
          NanoRuntimeApi.instance.notifyRuleEvent(title: title, body: body),
      shareMedia: (path, contact, caption) => const WhatsAppMediaShare()
          .shareFile(path: path, contact: contact, caption: caption),
    ),
  );
});

/// Filtro por contacto: en modo «contactos seleccionados» solo admite chats
/// cuyo ownership pertenece al bot. Compartido por reglas y borradores IA.
bool _allowsNotification(Ref ref, NotificationObject notification) {
  final settings = ref.read(settingsProvider);
  final isWhatsApp =
      notification.packageName == MessagingPackage.whatsapp ||
      notification.packageName == MessagingPackage.whatsappBusiness;
  if (!isWhatsApp || settings.waTargetContactsMode != 'selected') return true;
  final identity = resolveConversationIdentity(notification);
  final owner = ConversationOwnershipPolicy.ownershipForNotification(
    store: ref.read(conversationOwnershipStoreProvider),
    conversationId: identity.key.id,
    notification: notification,
  );
  return owner?.owner == ConversationOwner.bot;
}
