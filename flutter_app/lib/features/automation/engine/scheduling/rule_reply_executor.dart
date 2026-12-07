import '../../domain/automation_goal.dart';
import '../../domain/automation_result.dart';
import '../../personal_agent/domain/conversation_autonomy_mode.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer.dart';
import '../governance/rule_execution_authority.dart';
import '../messaging/conversation_key.dart' show resolveConversationIdentity;
import '../messaging/incoming_message.dart';
import '../messaging/pending_reply_store.dart';
import '../messaging/reply_capability.dart';
import '../notifications/notification_object.dart';
import 'messaging_metrics.dart';
import 'rule_dispatch_result.dart';
import 'rule_draft_composer_helper.dart';
import 'rule_draft_retainer.dart';
import 'scheduled_rule.dart';
import 'turn_supersede_guard.dart';

/// QUÉ HACE: Ejecuta la rama `RuleAction.reply` de `RuleDispatcher` respetando
/// control de versión por turno (`TurnSupersedeGuard`), retención en borrador y
/// despacho verificado por `AutomationCoordinator`.
/// CÓMO FUNCIONA: Si la política o decisión exige confirmación humana, delega en
/// `RuleDraftRetainer.retainDraft` (que además notifica al usuario).
/// POR QUÉ: Aísla la lógica de composición y despacho de respuestas para mantener
/// cada archivo por debajo de 200 líneas.
class RuleReplyExecutor {
  const RuleReplyExecutor._();

  static Future<RuleDispatchResult> execute({
    required ScheduledRule rule,
    required NotificationObject notif,
    required int? capturedConversationVersion,
    required bool Function() permitsPreparation,
    required bool Function() permitsSideEffect,
    required ConversationReplyComposer? composer,
    required TurnSupersedeGuard? supersedeGuard,
    required Duration Function()? replyDelay,
    required ConversationDecisionContext Function(NotificationObject)? decisionContext,
    required PendingReplyRepository? pendingReplyStore,
    required Future<AutomationResult> Function(AutomationGoal goal, {AutomationOptions? options}) executeGoal,
  }) async {
    if (notif.sender.isEmpty) {
      return _res(rule.id, RuleOutcome.failed, 'notificación sin remitente');
    }
    final conversationId = resolveConversationIdentity(notif).key.id;
    final conversationVersion =
        capturedConversationVersion ??
        supersedeGuard?.versionOf(conversationId) ??
        0;
    var text = rule.message;
    ConversationDraftResult? dynamicDraftResult;
    if (text.trim().isEmpty && rule.dynamicReply) {
      if (composer == null) {
        return _res(rule.id, RuleOutcome.failed, 'regla dinámica sin motor de redacción disponible');
      }
      final result = await composer.compose(
        notif,
        decisionContext: decisionContext?.call(notif),
      );
      if (result == null || !result.hasReply) {
        return _res(rule.id, RuleOutcome.failed, 'compositor sin respuesta o reply vacío');
      }
      dynamicDraftResult = result;
      if (supersedeGuard != null &&
          supersedeGuard.versionOf(conversationId) != conversationVersion) {
        MessagingMetrics.superseded();
        return _res(rule.id, RuleOutcome.ignored, 'turno superado: llegó un mensaje nuevo durante el borrador');
      }
      if (result.decision.action == DialogueDecisionAction.ignore) {
        return _res(
          rule.id,
          RuleOutcome.ignored,
          result.decision.reasons.isNotEmpty
              ? result.decision.reasons.join('; ')
              : 'turno ignorado por política de diálogo/calidad',
        );
      }
      if (!result.decision.autoSend || !permitsSideEffect()) {
        if (permitsPreparation() && result.text.trim().isNotEmpty) {
          return RuleDraftRetainer.retainDraft(
            store: pendingReplyStore,
            rule: rule,
            notification: notif,
            text: result.text,
            suggestions: result.suggestions,
            reason: !result.decision.autoSend
                ? result.decision.reasons.join('; ')
                : 'requiere confirmación por política de identidad o control humano',
          );
        }
        return _res(rule.id, RuleOutcome.failed, 'decisión automática ${result.decision.disposition.name}');
      }
      text = result.text;
    } else if (text.trim().isEmpty) {
      return _res(rule.id, RuleOutcome.failed, 'regla sin mensaje de respuesta');
    }
    if (decisionContext?.call(notif).autonomyMode ==
            ConversationAutonomyMode.suggestions ||
        !permitsSideEffect()) {
      if (!permitsPreparation()) {
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason: 'la política cambió durante el borrador',
        );
      }
      return RuleDraftRetainer.retainDraft(
        store: pendingReplyStore,
        rule: rule,
        notification: notif,
        text: text,
        suggestions: dynamicDraftResult?.suggestions ?? const [],
        reason: 'modo sugerencias o retención preventiva',
      );
    }
    final capability = ReplyCapabilityRef.fromNotification(notif);
    if (capability == null || !capability.isUsable) {
      if (pendingReplyStore != null && text.trim().isNotEmpty) {
        return RuleDraftRetainer.retainDraft(
          store: pendingReplyStore,
          rule: rule,
          notification: notif,
          text: text,
          suggestions: dynamicDraftResult?.suggestions ?? const [],
          reason: 'sin RemoteInput: borrador preparado para revisión',
        );
      }
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'notificación sin capacidad RemoteInput observada válida',
      );
    }
    if (replyDelay != null) {
      final delay = replyDelay();
      if (delay > Duration.zero) await Future<void>.delayed(delay);
    }
    if (supersedeGuard != null &&
        supersedeGuard.versionOf(conversationId) != conversationVersion) {
      MessagingMetrics.superseded();
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.ignored,
        reason: 'turno superado antes del envío',
      );
    }
    if (!permitsSideEffect()) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.ignored,
        reason: 'control humano o política cambió durante el borrador',
      );
    }
    final AutomationResult result;
    try {
      result = await executeGoal(
        AutomationGoal(text: 'responde a ${notif.sender} que $text'),
        options: AutomationOptions(
          authority: RuleExecutionAuthority.fromRule(rule),
          replyCapability: capability,
          replyText: text,
          incomingEventId: IncomingMessage.fromNotification(notif).eventId,
          isCurrent: () => permitsSideEffect() &&
              (supersedeGuard == null || supersedeGuard.versionOf(conversationId) == conversationVersion),
        ),
      );
    } catch (e) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'excepción en ejecución: $e',
      );
    }
    return RuleDraftComposerHelper.finalizeReplyOutcome(
      ruleId: rule.id,
      result: result,
      text: text,
      supersedeGuard: supersedeGuard,
      conversationId: conversationId,
      conversationVersion: conversationVersion,
    );
  }

  static RuleDispatchResult _res(String id, RuleOutcome out, String reason) =>
      RuleDispatchResult(ruleId: id, outcome: out, reason: reason);
}
