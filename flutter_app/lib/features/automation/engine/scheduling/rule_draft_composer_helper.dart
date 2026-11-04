import '../../domain/automation_result.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer.dart';
import '../messaging/pending_reply_store.dart';
import '../notifications/notification_object.dart';
import 'messaging_metrics.dart';
import 'rule_dispatch_result.dart';
import 'rule_draft_retainer.dart';
import 'scheduled_rule.dart';
import 'turn_supersede_guard.dart';

/// QUÉ HACE: Ejecuta la rama `RuleAction.draft` de `RuleDispatcher` y finaliza
/// el mapeo de resultados de `RuleAction.reply` respetando `TurnSupersedeGuard`.
/// CÓMO FUNCIONA: Si la composición es exitosa y la política permite preparar,
/// delega el almacenamiento y la notificación en `RuleDraftRetainer.retainDraft`.
/// POR QUÉ: Mantiene tanto `rule_dispatcher.dart` como `rule_reply_executor.dart`
/// por debajo de 200 líneas con responsabilidades separadas.
class RuleDraftComposerHelper {
  const RuleDraftComposerHelper._();

  static Future<RuleDispatchResult> executeDraftAction({
    required ScheduledRule rule,
    required NotificationObject notif,
    required bool Function() permitsPreparation,
    required ConversationReplyComposer? composer,
    required ConversationDecisionContext Function(NotificationObject)?
    decisionContext,
    required PendingReplyRepository? pendingReplyStore,
  }) async {
    if (pendingReplyStore == null) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'sin almacén de borradores disponible',
      );
    }
    if (composer != null) {
      final result = await composer.compose(
        notif,
        decisionContext: decisionContext?.call(notif),
      );
      if (result != null && result.hasReply && permitsPreparation()) {
        return RuleDraftRetainer.retainDraft(
          store: pendingReplyStore,
          rule: rule,
          notification: notif,
          text: result.text,
          suggestions: result.suggestions,
        );
      }
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.failed,
        reason: 'el motor no produjo borrador permitido',
      );
    }
    if (rule.message.trim().isNotEmpty && permitsPreparation()) {
      return RuleDraftRetainer.retainDraft(
        store: pendingReplyStore,
        rule: rule,
        notification: notif,
        text: rule.message,
      );
    }
    return RuleDispatchResult(
      ruleId: rule.id,
      outcome: RuleOutcome.failed,
      reason: 'regla de borrador sin mensaje estático ni compositor',
    );
  }

  static RuleDispatchResult finalizeReplyOutcome({
    required String ruleId,
    required AutomationResult result,
    required String text,
    required TurnSupersedeGuard? supersedeGuard,
    required String conversationId,
    required int conversationVersion,
  }) {
    final mapped = switch (result.status) {
      AutomationResultStatus.completed => RuleOutcome.replyVerified,
      AutomationResultStatus.completedUnverified =>
        RuleOutcome.replyDispatchedUnverified,
      AutomationResultStatus.outcomeUnknown => RuleOutcome.outcomeUnknown,
      _ => RuleOutcome.failed,
    };
    final outcome = RuleDispatchResult(
      ruleId: ruleId,
      outcome: mapped,
      automationResult: result,
      reason: result.reason,
      dispatchedText: text,
    );
    if (!outcome.isReplyAttempt &&
        supersedeGuard != null &&
        supersedeGuard.versionOf(conversationId) != conversationVersion) {
      return RuleDispatchResult(
        ruleId: ruleId,
        outcome: RuleOutcome.ignored,
        reason: 'turno superado durante la preparación del envío',
      );
    }
    if (mapped == RuleOutcome.replyVerified ||
        mapped == RuleOutcome.replyDispatchedUnverified) {
      MessagingMetrics.increment('draftsSent');
      MessagingMetrics.emit();
    }
    return outcome;
  }
}
