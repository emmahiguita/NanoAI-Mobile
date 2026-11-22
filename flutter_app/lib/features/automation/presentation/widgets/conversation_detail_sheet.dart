import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../../../core/providers/settings_provider.dart'
    show settingsProvider;
import '../../../../core/services/execution_budget.dart';
import '../../../../core/services/nano_runtime_api.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import '../../application/automation_coordinator_provider.dart';
import '../../domain/notification_attachment_codec.dart';
import '../../application/whatsapp_contacts_provider.dart'
    show allWhatsAppContactsProvider;
import '../../engine/agent_dependencies.dart'
    show conversationAssignmentStoreProvider, conversationMemoryStoreProvider;
import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/business_product.dart';
import '../business/store/business_store_product_actions.dart';
import '../business/business_library_section_tabs.dart';
import '../../engine/messaging/conversation_agent.dart';
import '../../engine/messaging/conversation_group_resolver.dart';
import '../../engine/messaging/conversation_hub_providers.dart';
import '../../engine/messaging/conversation_key.dart'
    show canonicalConversationId, resolveConversationIdentity;
import '../../engine/messaging/conversation_memory.dart';
import '../../engine/messaging/whatsapp_capability_resolver.dart';
import '../../engine/notifications/notification_object.dart';
import '../../engine/platform/ios_shortcuts_bridge.dart';
import '../../engine/platform/whatsapp_media_share.dart';
import '../../engine/platform/whatsapp_send_monitor.dart';
import '../../executors/notification_executor.dart' show DeviceNotification;
import '../../executors/notification_executor_provider.dart';
import '../../personal_agent/application/persona_context.dart'
    show personaContextProvider;
import '../../personal_agent/application/personal_reply_learning_service.dart';
import '../../personal_agent/domain/conversation_owner.dart';
import '../automation_visual_theme.dart';
import '../business/business_document_library_dialog.dart';
import '../messaging_center/messaging_chat_composer_controls.dart';
import '../messaging_center/messaging_chat_scaffold.dart';
import '../messaging_center/messaging_chat_zoom.dart';
import '../messaging_center/messaging_center_providers.dart'
    show allHubConversationsProvider, liveNotificationStreamProvider;
import '../messaging_center/whatsapp_web_history_view.dart';
import '../messaging_center/conversation_hub_action_controller.dart';
import '../messaging_center/notification_history_view.dart';
import '../messaging_center/outbound_history_reconciliation.dart';
import '../messaging_center/local_attachment_history.dart';
import '../../engine/web_bridge/whatsapp_web_bridge_controller.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import '../whatsapp_web/whatsapp_web_session_ownership.dart';
import 'conversation_history_resolver.dart';
import '../messaging_center/messaging_conversation_identity.dart';
import '../../engine/messaging/canonical_message_store.dart';
import '../../engine/messaging/canonical_message.dart';
import '../../engine/messaging/canonical_prompt_memory.dart';
import '../../engine/messaging/notification_canonical_mapper.dart';
import 'conversation_media_bubble.dart';
import 'conversation_phone_resolver.dart';
import 'message_event_time.dart';
import 'conversation_detail_bubble_motion.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:nanoai/core/widgets/navigation/nano_owl_vector_icon.dart';
import 'nano_floating_suggestion_text.dart';
import 'package:nanoai/core/widgets/nano_glass_window_tracker.dart'
    show NanoNavigationCoverPageRoute;
import '../../engine/execution/agent_executor.dart';
import '../../engine/perception/nano_selector.dart';
import '../multimedia_composer/multimedia_composer.dart';
part 'conversation_detail_header_view.dart';
part 'conversation_detail_control_bar.part.dart';
part 'conversation_detail_state.part.dart';
part 'conversation_detail_sources.part.dart';
part 'conversation_detail_empty_view.dart';
part 'conversation_detail_chat_view.dart';
part 'conversation_detail_bubbles.part.dart';
part 'conversation_detail_input_view.dart';
part 'conversation_detail_suggestions_view.dart';
part 'conversation_detail_composer_view.dart';
part 'conversation_detail_composer_buttons.part.dart';
part 'conversation_detail_agent_picker.dart';
part 'conversation_detail_form_picker.dart';
part 'conversation_detail_attachments.dart';
part 'conversation_detail_attachments_share.part.dart';
part 'conversation_detail_voice_note.part.dart';
part 'conversation_detail_library.dart';
part 'conversation_detail_store_share.part.dart';
part 'conversation_detail_notifications.dart';
part 'conversation_detail_live_history.dart';
part 'conversation_detail_notification_factory.dart';
part 'conversation_detail_controller.dart';
part 'conversation_detail_sender.dart';
part 'conversation_detail_web_sender.part.dart';
part 'conversation_detail_group_sender.dart';
part 'conversation_detail_direct_sender.dart';
part 'conversation_detail_style_learning.dart';
part 'conversation_detail_responsive_body.dart';
part 'conversation_detail_typewriter.dart';

class ConversationDetailSheet extends ConsumerStatefulWidget {
  final ConversationSummaryItem item;
  final bool autoOpenAttachments;
  static const List<String> _sfFallback = ['.SF UI Text', 'Inter', 'Roboto'];
  const ConversationDetailSheet({
    super.key,
    required this.item,
    this.autoOpenAttachments = false,
  });

  /// Abre el chat en la pila principal y mantiene la bandeja debajo.
  /// La sesión Web queda reservada hasta que la pantalla salga del navegador.
  static Future<void> show(
    BuildContext context,
    ConversationSummaryItem item, {
    bool autoOpenAttachments = false,
  }) async {
    final isWeb = {
      item.conversationId,
      ...item.conversationAliases,
    }.any((id) => id.startsWith('waweb:'));
    if (isWeb) WhatsAppWebSessionOwnership.foreground.value = true;
    try {
      if (isWeb) {
        await WidgetsBinding.instance.endOfFrame;
        if (!context.mounted) return;
      }
      if (!context.mounted) return;
      final route = NanoNavigationCoverPageRoute<void>(
        settings: const RouteSettings(name: 'messaging/conversation'),
        builder: (_) => ConversationDetailSheet(
          item: item,
          autoOpenAttachments: autoOpenAttachments,
        ),
      );
      await Navigator.of(context, rootNavigator: true).push(route);
      if (isWeb) await route.completed;
    } finally {
      if (isWeb) WhatsAppWebSessionOwnership.foreground.value = false;
    }
  }

  @override
  ConsumerState<ConversationDetailSheet> createState() =>
      _ConversationDetailSheetState();
}
