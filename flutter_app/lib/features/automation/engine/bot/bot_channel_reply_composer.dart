// bot_channel_reply_composer.dart
//
// QUÉ HACE:
// Conecta los bots de Bot Studio ([BotRepository] + [BotAgentDispatcher]) con el
// pipeline real de notificaciones entrantes (WhatsApp, WhatsApp Business y Telegram).
//
// CÓMO FUNCIONA:
// Implementa [ConversationReplyComposer] como decorador: si existe un bot habilitado
// en Bot Studio para el canal de la notificación, despacha el evento por ReAct/RBAC
// y empaqueta la respuesta respetando gobernanza; si no aplica, delega al compositor base.
//
// POR QUÉ:
// Activa los bots especializados en canales reales sin duplicar pipelines ni romper
// el aprendizaje de estilo de Nano Personal en WhatsApp.

library;

import 'package:flutter/foundation.dart' show debugPrint;
import '../../application/bot/bot_repository.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../../personal_agent/application/conversation_decision_engine.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer_models.dart';
import '../messaging/conversation_key.dart' show resolveConversationIdentity;
import '../messaging/messaging_channel.dart';
import '../notifications/conversation_understanding.dart';
import '../notifications/notification_object.dart';
import 'bot_agent_dispatcher.dart';
import 'bot_policy_helpers.dart';

/// Decorador de [ConversationReplyComposer] que enruta canales hacia Bot Studio.
final class BotChannelReplyComposer implements ConversationReplyComposer {
  const BotChannelReplyComposer({
    required ConversationReplyComposer delegate,
    required BotRepository repository,
    required BotAgentDispatcher Function() dispatcherProvider,
    ConversationDecisionEngine decisionEngine = const ConversationDecisionEngine(),
  }) : _delegate = delegate,
       _repository = repository,
       _dispatcherProvider = dispatcherProvider,
       _decisionEngine = decisionEngine;

  final ConversationReplyComposer _delegate;
  final BotRepository _repository;
  final BotAgentDispatcher Function() _dispatcherProvider;
  final ConversationDecisionEngine _decisionEngine;

  @override
  Future<ConversationDraftResult?> compose(
    NotificationObject notification, {
    ConversationDecisionContext? decisionContext,
  }) async {
    final match = await _matchBotForNotification(notification);
    if (match.mutedByBot) return null;
    final bot = match.bot;
    if (bot == null) {
      return _delegate.compose(notification, decisionContext: decisionContext);
    }

    final text = notification.interpretableText.trim();
    if (text.isEmpty) {
      return _delegate.compose(notification, decisionContext: decisionContext);
    }

    final channel = _botChannelKey(notification.packageName);
    final identity = resolveConversationIdentity(notification).key;
    final event = BotEvent(
      id: 'notif_${notification.postTime}_${notification.key.hashCode}',
      type: BotEventType.message,
      channel: channel,
      senderId: notification.senderKey.isNotEmpty
          ? notification.senderKey
          : notification.sender,
      senderName: notification.sender,
      payload: {
        'text': text,
        'packageName': notification.packageName,
        'conversationId': identity.id,
        'isGroup': notification.isGroup,
      },
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        notification.messageTimestamp > 0
            ? notification.messageTimestamp
            : notification.postTime,
      ),
    );

    try {
      final result = await _dispatcherProvider().dispatch(bot: bot, event: event);
      final reply = result.responseMessage.trim();
      if (result.isSuccess && reply.isNotEmpty) {
        final ctx = decisionContext ?? const ConversationDecisionContext();
        return packConversationDraftResult(
          reply: reply,
          understanding: ConversationUnderstanding(
            intent: 'bot_studio:${bot.role.key}',
            relation: bot.name,
            reply: reply,
          ),
          suggestions: [reply],
          context: ctx,
          conversationId: identity.id,
          isFastPath: false,
          decisionEngine: _decisionEngine,
          allowRepair: false,
        );
      }
    } catch (e) {
      debugPrint('[BotChannelReplyComposer] Fallback por error en ${bot.id}: $e');
    }

    return _delegate.compose(notification, decisionContext: decisionContext);
  }

  @override
  Future<List<String>> composeSuggestions(
    NotificationObject notification, {
    int maxSuggestions = 3,
    ConversationDecisionContext? decisionContext,
  }) => _delegate.composeSuggestions(
    notification,
    maxSuggestions: maxSuggestions,
    decisionContext: decisionContext,
  );

  /// Selecciona un bot habilitado para el canal y el remitente, respetando listas de silencio.
  Future<({BotDefinition? bot, bool mutedByBot})> _matchBotForNotification(NotificationObject notif) async {
    final channel = _botChannelKey(notif.packageName);
    final bots = await _repository.listBots();
    final enabledForChannel = bots.where((b) => b.enabled && b.channels.contains(channel)).toList();
    if (enabledForChannel.isEmpty) return (bot: null, mutedByBot: false);

    final sender = notif.sender.isNotEmpty ? notif.sender : notif.senderKey;
    final candidates = channel == 'whatsapp'
        ? enabledForChannel.where((b) => b.id != 'bot_personal_default').toList()
        : enabledForChannel;
    if (candidates.isEmpty) return (bot: null, mutedByBot: false);

    for (final b in candidates) {
      if (b.isContactAllowed(sender) && b.isContactAllowed(notif.senderKey)) {
        return (bot: b, mutedByBot: false);
      }
    }
    final explicitlyMuted = candidates.any(
      (b) => b.mutedContacts.any((m) => sender.toLowerCase().contains(m.toLowerCase())),
    );
    return (bot: null, mutedByBot: explicitlyMuted);
  }

  static String _botChannelKey(String packageName) {
    final logical = channelForPackage(packageName);
    return logical == 'whatsapp.business' ? 'whatsapp_business' : logical;
  }
}
