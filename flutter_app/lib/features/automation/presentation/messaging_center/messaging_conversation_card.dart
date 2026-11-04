import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../application/automation_coordinator_provider.dart';
import '../../domain/messaging_platform.dart';
import '../../engine/messaging/conversation_hub_providers.dart';
import '../../personal_agent/application/conversation_ownership_policy.dart';
import '../../personal_agent/domain/conversation_owner.dart';
import 'conversation_hub_action_controller.dart';
import 'messaging_conversation_avatar.dart';
import 'local_attachment_history.dart';
import 'messaging_chat_agent_icon.dart';
import 'messaging_conversation_time.dart';

/// Resume la conversación y ofrece acceso directo a su detalle, IA y opciones.
class MessagingConversationCard extends ConsumerWidget {
  const MessagingConversationCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onMore,
    this.isLive = false,
  });

  final ConversationSummaryItem item;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final bool isLive;

  /// Usa texto del tema y altura flexible para que la fila crezca con su contenido.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final platform = MessagingPlatform.fromPackageAndAgent(
      item.packageName,
      item.agentId,
    );
    final summary = LocalAttachmentHistory.preview(item.lastMessage);
    final preview = item.isGroup && item.lastSender?.isNotEmpty == true
        ? '${item.lastSender}: $summary'
        : summary;
    final time = item.lastTimeLabel.isNotEmpty
        ? item.lastTimeLabel
        : formatMessagingTimestamp(item.lastAtMs);
    final status = item.hasPendingReply
        ? 'Pendiente'
        : (isLive ? 'En vivo' : '');
    final metadata = [
      item.appLabel,
      if (time.isNotEmpty) time,
      if (status.isNotEmpty) status,
    ].join(' · ');

    final targetMode = ref.watch(settingsProvider).waTargetContactsMode;
    final ownership = ConversationOwnershipPolicy.ownershipForConversation(
      store: ref.watch(conversationOwnershipStoreProvider),
      conversationId: item.conversationId,
      packageName: item.packageName,
      isGroup: item.isGroup,
      aliases: item.conversationAliases,
    );
    final isBotActive = !ConversationOwnershipPolicy.humanOwns(
      targetContactsMode: targetMode,
      ownership: ownership,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                MessagingConversationAvatar(
                  item: item,
                  platform: platform,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: item.hasPendingReply
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      if (preview.isNotEmpty)
                        Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      const SizedBox(height: 4),
                      Text(
                        metadata,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: status.isEmpty
                              ? colors.onSurfaceVariant
                              : colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: isBotActive
                      ? 'Pausar Nano en este chat'
                      : 'Activar Nano en este chat',
                  icon: MessagingChatAgentIcon(active: isBotActive),
                  onPressed: () => _toggleAgent(context, ref, isBotActive),
                ),
                if (onMore != null)
                  IconButton(
                    tooltip: 'Opciones de conversación',
                    onPressed: onMore,
                    icon: const Icon(Icons.more_vert_rounded),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Delega la pausa y reactivación al controlador de asignación del centro.
  Future<void> _toggleAgent(
    BuildContext context,
    WidgetRef ref,
    bool isBotActive,
  ) async {
    HapticFeedback.lightImpact();
    final owner = isBotActive ? ConversationOwner.human : ConversationOwner.bot;
    try {
      await ref
          .read(conversationHubActionControllerProvider)
          .setOwnership(item, owner);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar el cambio de Nano IA.'),
        ),
      );
    }
  }
}
