// bot_studio_whatsapp_composer.dart — Puente real entre Bot Studio y el listener de WhatsApp.
// QUÉ HACE: Conecta los bots configurados en Bot Studio (`Nano Personal (EMMA)` para WhatsApp y
//   `Nano Ventas & Negocio` para WhatsApp Business) al compositor canónico de notificaciones.
// CÓMO FUNCIONA: Aplica el patrón Decorator sobre [ConversationReplyComposer]: preserva toda la
//   gobernanza, handoff y NLU del compositor base, resuelve el [BotDefinition] activo para el
//   canal (`whatsapp` / `whatsapp_business`) y genera la respuesta vía [BotAgentDispatcher]
//   (con escudo OWASP ASI01, tono/reglas del Bot Studio y fallback de contexto compacto).
// POR QUÉ EXISTE: Cierra la brecha entre Bot Studio y WhatsApp real sin duplicar pipeline (< 140L).
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../../application/bot/bot_repository.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../../domain/bot/bot_role.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer_models.dart';
import '../notifications/notification_object.dart';
import 'bot_agent_dispatcher.dart';

/// Decorador de [ConversationReplyComposer] que enruta WhatsApp entrante al bot activo de Bot Studio.
final class BotStudioWhatsAppComposer implements ConversationReplyComposer {
  const BotStudioWhatsAppComposer({
    required ConversationReplyComposer base,
    required BotAgentDispatcher Function() dispatcherSource,
    required String? Function() activeBotIdSource,
    BotRepository? repository,
  }) : _base = base,
       _dispatcherSource = dispatcherSource,
       _activeBotIdSource = activeBotIdSource,
       _repository = repository;

  final ConversationReplyComposer _base;
  final BotAgentDispatcher Function() _dispatcherSource;
  final String? Function() _activeBotIdSource;
  final BotRepository? _repository;

  @override
  Future<ConversationDraftResult?> compose(
    NotificationObject notification, {
    ConversationDecisionContext? decisionContext,
  }) async {
    final baseResult = await _base.compose(
      notification,
      decisionContext: decisionContext,
    );
    // Preserva respuestas comerciales verificadas (precio, stock, ficha, pedido borrador)
    // y derivaciones a humano sin sobrescribirlas con generación libre del LLM.
    if (baseResult == null ||
        baseResult.decision.disposition == ConversationDisposition.needsHuman ||
        baseResult.understanding.intent == 'business_commercial') {
      return baseResult;
    }

    final channel = _resolveChannel(notification.packageName);
    if (channel == null) return baseResult;

    final bot = await _resolveBotForChannel(channel);
    if (bot == null) return baseResult;

    final incomingText = notification.messageText.trim().isNotEmpty
        ? notification.messageText.trim()
        : notification.text.trim();
    if (incomingText.isEmpty) return baseResult;

    try {
      final ts = notification.messageTimestamp > 0
          ? notification.messageTimestamp
          : DateTime.now().millisecondsSinceEpoch;
      final convId = notification.conversationId.isNotEmpty
          ? notification.conversationId
          : notification.key;
      final event = BotEvent(
        id: 'wa_${ts}_${convId.hashCode}',
        type: BotEventType.message,
        channel: channel,
        senderId: convId,
        senderName: notification.sender,
        payload: {
          'text': incomingText,
          'packageName': notification.packageName,
          'isGroup': notification.isGroup,
        },
        timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      );
      final botRes = await _dispatcherSource().dispatch(
        bot: bot,
        event: event,
        confirmed: false,
      );
      final reply = botRes.responseMessage.trim();
      if (botRes.isSuccess && reply.isNotEmpty) {
        return ConversationDraftResult(
          text: reply,
          understanding: baseResult.understanding,
          decision: baseResult.decision,
          role: baseResult.role,
          conversationId: baseResult.conversationId,
          suggestions: baseResult.suggestions,
          isFastPath: false,
          isRepaired: baseResult.isRepaired,
        );
      }
    } catch (err) {
      debugPrint('[BotStudioWA] Fallback al compositor base por error: $err');
    }
    return baseResult;
  }

  @override
  Future<List<String>> composeSuggestions(
    NotificationObject notification, {
    int maxSuggestions = 3,
    ConversationDecisionContext? decisionContext,
  }) => _base.composeSuggestions(
    notification,
    maxSuggestions: maxSuggestions,
    decisionContext: decisionContext,
  );

  static String? _resolveChannel(String packageName) {
    final pkg = packageName.trim().toLowerCase();
    if (pkg == 'com.whatsapp.w4b') return 'whatsapp_business';
    if (pkg == 'com.whatsapp') return 'whatsapp';
    if (pkg.contains('telegram')) return 'telegram';
    return null;
  }

  Future<BotDefinition?> _resolveBotForChannel(String channel) async {
    final repo = _repository ?? BotRepository.instance;
    final bots = (await repo.listBots())
        .where((b) => b.enabled && b.channels.contains(channel))
        .toList();
    if (bots.isEmpty) return null;

    final activeId = _activeBotIdSource();
    if (activeId != null) {
      for (final b in bots) {
        if (b.id == activeId) return b;
      }
    }
    final preferredRole = channel == 'whatsapp_business' ? BotRole.sales : BotRole.personal;
    for (final b in bots) {
      if (b.role == preferredRole) return b;
    }
    return bots.first;
  }
}
