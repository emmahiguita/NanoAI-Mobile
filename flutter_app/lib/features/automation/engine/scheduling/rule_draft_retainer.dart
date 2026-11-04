import 'dart:async';

import '../messaging/conversation_key.dart' show resolveConversationIdentity;
import '../messaging/pending_reply.dart';
import '../messaging/pending_reply_store.dart';
import '../messaging/reply_capability.dart';
import '../notifications/nano_own_notifications_client.dart';
import '../notifications/notification_object.dart';
import 'rule_dispatch_result.dart';
import 'scheduled_rule.dart';

/// QUÉ HACE: Gestiona la creación de avisos propios (`RuleAction.notify`), la
/// retención de borradores pendientes (`RuleOutcome.drafted`) con alerta nativa,
/// las reglas sin notificación entrante (`dispatchScheduled`) y el envío multimedia.
/// CÓMO FUNCIONA: En `notifyOnIncoming` combina el remitente/mensaje entrante con
/// la nota personalizada `rule.message`. En `retainDraft` persiste el `PendingReply`
/// y dispara `NanoOwnNotificationsClient.notifyDraftReady`.
/// POR QUÉ: Mantiene `rule_dispatcher.dart` por debajo de 200 líneas y asegura
/// visibilidad en notificaciones y en el Búho.
class RuleDraftRetainer {
  const RuleDraftRetainer._();

  static Future<RuleDispatchResult> dispatchScheduled({
    required ScheduledRule rule,
    required Future<bool> Function(String title, String body)? notifyLocal,
  }) async {
    switch (rule.action) {
      case RuleAction.notify:
        if (notifyLocal == null) {
          return RuleDispatchResult(ruleId: rule.id, outcome: RuleOutcome.notified);
        }
        final body = rule.message.isEmpty
            ? 'La regla "${rule.id}" disparó a esta hora.'
            : rule.message;
        final ok = await notifyLocal('Nano: recordatorio', body);
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: ok ? RuleOutcome.notified : RuleOutcome.failed,
          reason: ok ? '' : 'el aviso local no se pudo publicar',
        );
      case RuleAction.draft:
        return RuleDispatchResult(ruleId: rule.id, outcome: RuleOutcome.drafted);
      case RuleAction.reply:
      case RuleAction.sendMedia:
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.failed,
          reason:
              'trigger por hora sin remitente — '
              'para responder o enviar un archivo usa un trigger de notificación',
        );
      case RuleAction.sendMessage:
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.failed,
          reason: 'los mensajes programados se ejecutan por AlarmManager nativo',
        );
    }
  }

  static Future<RuleDispatchResult> notifyOnIncoming({
    required ScheduledRule rule,
    required NotificationObject notif,
    required Future<bool> Function(String title, String body)? notifyLocal,
  }) async {
    if (notifyLocal == null) {
      return RuleDispatchResult(ruleId: rule.id, outcome: RuleOutcome.notified);
    }
    final title = notif.sender.isEmpty
        ? 'Nano: mensaje nuevo'
        : 'Nano: ${notif.sender}';
    final note = rule.message.trim();
    final incomingText = notif.text.trim();
    final String body;
    if (note.isNotEmpty && incomingText.isNotEmpty) {
      body = '$note\n«$incomingText»';
    } else if (note.isNotEmpty) {
      body = note;
    } else if (incomingText.isNotEmpty) {
      body = incomingText;
    } else {
      body = 'Un mensaje activó la regla ${rule.id}.';
    }
    final ok = await notifyLocal(title, body);
    return RuleDispatchResult(
      ruleId: rule.id,
      outcome: ok ? RuleOutcome.notified : RuleOutcome.failed,
      reason: ok ? '' : 'el aviso local no se pudo publicar',
    );
  }

  static Future<RuleDispatchResult> retainDraft({
    required PendingReplyRepository? store,
    required ScheduledRule rule,
    required NotificationObject notification,
    required String text,
    List<String> suggestions = const [],
    String reason = 'borrador preparado para aprobación',
  }) async {
    if (store == null || text.trim().isEmpty) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'sin almacén de borradores o texto para revisión',
      );
    }
    final capability = ReplyCapabilityRef.fromNotification(notification);
    final now = DateTime.now();
    final draft = PendingReply(
      id: 'pending_${now.microsecondsSinceEpoch}_${rule.id}',
      conversationId: resolveConversationIdentity(notification).key.id,
      packageName: notification.packageName,
      sender: notification.sender,
      originalMessage: notification.text,
      draftText: text.trim(),
      suggestions: suggestions.isNotEmpty ? suggestions : [text.trim()],
      sourceRuleId: rule.id,
      notificationKey: notification.key,
      notificationPostTime: notification.postTime,
      actionIndex: capability?.actionIndex ?? notification.actionIndex,
      remoteInputKey:
          capability?.remoteInputResultKey ?? notification.remoteInputKey,
      contextFingerprint: capability?.contextFingerprint ?? '',
      status: PendingReplyStatus.pending,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );
    try {
      await store.save(draft);
      unawaited(NanoOwnNotificationsClient.notifyDraftReady(draft));
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.drafted,
        reason: reason,
      );
    } on Object catch (error) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'no se pudo guardar el borrador: $error',
      );
    }
  }

  static Future<RuleDispatchResult> dispatchMedia({
    required ScheduledRule rule,
    required NotificationObject notif,
    required Future<bool> Function(String path, String contact, String caption)?
    shareMedia,
  }) async {
    final mediaPath = rule.mediaPath;
    if (mediaPath == null || mediaPath.trim().isEmpty || notif.sender.isEmpty) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'regla de archivo sin adjunto o notificación sin remitente',
      );
    }
    if (shareMedia == null) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'sin canal de envío de archivos disponible',
      );
    }
    try {
      final launched = await shareMedia(mediaPath, notif.sender, rule.message);
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: launched ? RuleOutcome.mediaLaunched : RuleOutcome.failed,
        reason: launched ? '' : 'la app de destino no aceptó el archivo',
        dispatchedText: rule.message,
      );
    } catch (e) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'excepción en envío de archivo: $e',
      );
    }
  }
}
