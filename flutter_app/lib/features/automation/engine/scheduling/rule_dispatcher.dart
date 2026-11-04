/// RuleDispatcher (T3.3 + WA-DEDUPE-03) — ejecuta una regla matcheada vía el
/// MISMO AutomationCoordinator (nunca un agente paralelo).
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../../domain/automation_goal.dart';
import '../../domain/automation_result.dart';
import '../../personal_agent/application/conversation_decision_engine.dart';
import '../../personal_agent/domain/conversation_autonomy_mode.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../conversation/conversation_reply_composer.dart';
import '../language/pragmatic_fast_path.dart' show PragmaticFastPath;
import '../messaging/conversation_key.dart'
    show resolveConversationIdentity, ConversationIdentity;
import '../messaging/pending_reply_store.dart';
import '../notifications/notification_draft_writer.dart'
    show NotificationDraftSource;
import '../notifications/notification_object.dart';
import 'rule_dispatch_result.dart';
import 'rule_draft_composer_helper.dart';
import 'rule_draft_retainer.dart';
import 'rule_reply_executor.dart';
import 'scheduled_rule.dart';
import 'turn_supersede_guard.dart';

export 'rule_dispatch_result.dart' show RuleOutcome, RuleDispatchResult;

class RuleDispatcher {
  RuleDispatcher(
    this._execute, {
    ConversationReplyComposer? composer,
    NotificationDraftSource? draftSource,
    Future<bool> Function(String title, String body)? notifyLocal,
    Future<bool> Function(String path, String contact, String caption)?
    shareMedia,
    TurnSupersedeGuard? supersedeGuard,
    Duration Function()? replyDelay,
    ConversationDecisionEngine? decisionEngine,
    ConversationDecisionContext Function(NotificationObject)? decisionContext,
    @Deprecated('Las respuestas automáticas requieren modelo o evidencia real.')
    PragmaticFastPath? fastPath,
    Future<int> Function()? thermalStatus,
    PendingReplyRepository? pendingReplyStore,
  }) : _composer =
           composer ??
           (draftSource != null
               ? RuntimeConversationReplyComposer(
                   draftSource: draftSource,
                   decisionEngine:
                       decisionEngine ?? const ConversationDecisionEngine(),
                   thermalStatus: thermalStatus,
                   decisionContext: decisionContext,
                 )
               : null),
       _notifyLocal = notifyLocal,
       _shareMedia = shareMedia,
       _supersedeGuard = supersedeGuard,
       _replyDelay = replyDelay,
       _decisionContext = decisionContext,
       _pendingReplyStore = pendingReplyStore;

  final Future<AutomationResult> Function(
    AutomationGoal goal, {
    AutomationOptions? options,
  })
  _execute;
  final ConversationReplyComposer? _composer;
  final Future<bool> Function(String title, String body)? _notifyLocal;
  final Future<bool> Function(String path, String contact, String caption)?
  _shareMedia;
  final TurnSupersedeGuard? _supersedeGuard;
  final Duration Function()? _replyDelay;
  final ConversationDecisionContext Function(NotificationObject)?
  _decisionContext;
  final PendingReplyRepository? _pendingReplyStore;

  /// TRIG-01 — ejecuta una regla SIN notificación entrante (triggers de hora).
  Future<RuleDispatchResult> dispatchScheduled(ScheduledRule rule) =>
      RuleDraftRetainer.dispatchScheduled(
        rule: rule,
        notifyLocal: _notifyLocal,
      );

  Future<RuleDispatchResult> dispatch(
    ScheduledRule rule,
    NotificationObject notif, {
    int? capturedConversationVersion,
    bool Function()? isStillAllowed,
  }) async {
    bool permitsPreparation() {
      if (notif.isTruncated || !(isStillAllowed?.call() ?? true)) return false;
      final context = _decisionContext?.call(notif);
      if (context == null) return true;
      return context.groupReplyAllowed &&
          context.autonomyMode != ConversationAutonomyMode.disabled;
    }

    bool permitsSideEffect() {
      final context = _decisionContext?.call(notif);
      if (context != null &&
          (!context.personalAutoReplyAllowed ||
              context.humanOwnsConversation ||
              context.identityConfidence <
                  ConversationIdentity.safeToWriteThreshold)) {
        debugPrint('[rules] sideEffect rechazado por gobernanza/identidad');
        return false;
      }
      return permitsPreparation() &&
          context?.autonomyMode != ConversationAutonomyMode.suggestions;
    }

    if (((rule.action == RuleAction.reply || rule.action == RuleAction.draft) &&
            !permitsPreparation()) ||
        (rule.action == RuleAction.sendMedia && !permitsSideEffect())) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.ignored,
        reason: 'regla, autonomía, identidad u ownership no permite envío',
      );
    }
    if (capturedConversationVersion != null &&
        _supersedeGuard != null &&
        _supersedeGuard.versionOf(resolveConversationIdentity(notif).key.id) !=
            capturedConversationVersion) {
      return RuleDispatchResult(
        ruleId: rule.id,
        outcome: RuleOutcome.ignored,
        reason: 'turno superado antes de ejecutar la regla',
      );
    }

    switch (rule.action) {
      case RuleAction.notify:
        return RuleDraftRetainer.notifyOnIncoming(
          rule: rule,
          notif: notif,
          notifyLocal: _notifyLocal,
        );

      case RuleAction.draft:
        return RuleDraftComposerHelper.executeDraftAction(
          rule: rule,
          notif: notif,
          permitsPreparation: permitsPreparation,
          composer: _composer,
          decisionContext: _decisionContext,
          pendingReplyStore: _pendingReplyStore,
        );

      case RuleAction.reply:
        return RuleReplyExecutor.execute(
          rule: rule,
          notif: notif,
          capturedConversationVersion: capturedConversationVersion,
          permitsPreparation: permitsPreparation,
          permitsSideEffect: permitsSideEffect,
          composer: _composer,
          supersedeGuard: _supersedeGuard,
          replyDelay: _replyDelay,
          decisionContext: _decisionContext,
          pendingReplyStore: _pendingReplyStore,
          executeGoal: _execute,
        );

      case RuleAction.sendMessage:
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.failed,
          reason: 'una notificación entrante no ejecuta mensajes programados',
        );

      case RuleAction.sendMedia:
        return RuleDraftRetainer.dispatchMedia(
          rule: rule,
          notif: notif,
          shareMedia: _shareMedia,
        );
    }
  }
}
