import 'package:flutter/foundation.dart' show debugPrint;

import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer.dart';
import '../messaging/conversation_memory.dart';
import '../messaging/incoming_message.dart';
import '../messaging/messaging_package.dart';
import '../messaging/pending_reply_store.dart';
import '../notifications/notification_object.dart';
import '../platform/whatsapp_status_classifier.dart';
import 'rule_draft_retainer.dart';
import 'scheduled_rule.dart';
import 'trigger.dart' show NotificationTrigger;

/// QUÉ HACE: Redacta un borrador contextual real para un mensaje entrante que
/// ninguna regla respondió/redactó, lo guarda en `PendingReplyStore` y publica
/// la notificación interactiva de Nano (vía `RuleDraftRetainer.retainDraft`).
/// CÓMO FUNCIONA: Solo actúa si el usuario activó «Borradores IA en
/// notificaciones»; usa el compositor canónico (historial, persona, hechos de
/// negocio, modelo local o API) y registra el turno entrante en memoria.
/// POR QUÉ EXISTE: Sustituye las frases pregrabadas nativas por la redacción
/// contextual real, sin enviar nunca el mensaje automáticamente.
class IncomingDraftAssistant {
  IncomingDraftAssistant({
    required ConversationReplyComposer composer,
    required PendingReplyRepository store,
    required Future<bool> Function() enabled,
    ConversationMemoryStore? memory,
    void Function(String conversationId)? onInboundMessage,
    ConversationDecisionContext Function(NotificationObject)? decisionContext,
    bool Function(NotificationObject)? allowsNotification,
  }) : _composer = composer,
       _store = store,
       _enabled = enabled,
       _memory = memory,
       _onInboundMessage = onInboundMessage,
       _decisionContext = decisionContext,
       _allowsNotification = allowsNotification;

  final ConversationReplyComposer _composer;
  final PendingReplyRepository _store;
  final Future<bool> Function() _enabled;
  final ConversationMemoryStore? _memory;
  final void Function(String conversationId)? _onInboundMessage;
  final ConversationDecisionContext Function(NotificationObject)?
  _decisionContext;
  final bool Function(NotificationObject)? _allowsNotification;

  /// Evalúa elegibilidad y, si procede, deja un borrador pendiente de aprobación.
  /// Si [recordInbound] es `true` (cuando ninguna regla procesó el turno),
  /// persiste el mensaje entrante en memoria para conservar continuidad multi-turno.
  Future<void> maybeDraft(
    NotificationObject notif, {
    bool recordInbound = true,
  }) async {
    if (!_isEligible(notif)) return;
    try {
      if (!await _enabled()) return;
      final result = await _composer.compose(
        notif,
        decisionContext: _decisionContext?.call(notif),
      );
      if (recordInbound) {
        final incoming = IncomingMessage.fromNotification(notif);
        final convId = incoming.conversation.key.id;
        if (convId.isNotEmpty) {
          _memory?.appendInbound(
            incoming,
            atMs: DateTime.now().millisecondsSinceEpoch,
          );
          _onInboundMessage?.call(convId);
        }
      }
      if (result == null || !result.hasReply) {
        debugPrint('[incoming-draft] sin borrador del modelo; no se publica');
        return;
      }
      await RuleDraftRetainer.retainDraft(
        store: _store,
        rule: _ruleFor(notif.packageName),
        notification: notif,
        text: result.text,
        suggestions: result.suggestions,
        reason: 'borrador IA contextual al recibir mensaje',
      );
    } on Object catch (error) {
      debugPrint('[incoming-draft] falló: ${error.runtimeType}');
    }
  }

  // Filtros baratos antes de gastar inferencia: ecos, resúmenes, estados,
  // contactos excluidos y notificaciones sin respuesta directa.
  bool _isEligible(NotificationObject notif) =>
      isKnownMessagingPackage(notif.packageName) &&
      notif.sender.trim().isNotEmpty &&
      notif.canReply &&
      !notif.isSelf &&
      !notif.isSummary &&
      !WhatsAppStatusClassifier.shouldIgnoreFromChatHub(notif) &&
      (_allowsNotification?.call(notif) ?? true);

  // Regla sintética solo para trazar el origen del borrador (no se persiste).
  static ScheduledRule _ruleFor(String packageName) => ScheduledRule(
    id: 'incoming_draft_assistant',
    trigger: NotificationTrigger(packageName: packageName),
    action: RuleAction.draft,
    dynamicReply: true,
    createdAt: DateTime.now(),
    createdByUser: false,
  );
}
