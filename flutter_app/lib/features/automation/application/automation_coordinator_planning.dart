part of 'automation_coordinator.dart';

/// Estrategias de resolución de plan para [AutomationCoordinator].
///
/// Qué hace: encapsula las rutas previas al LLM (reply capability, catálogo
/// determinista con enriquecimiento WhatsApp, Candidate-First, AppLaunch y
/// fallback LLM) y mapea respuestas de gobernanza a [AutomationResult].
/// Cómo funciona: cada método devuelve el plan resuelto, un [AutomationResult]
/// terminal (si fue denegado/pausado) o `null` para ceder al siguiente nivel.
/// Por qué existe: aplica SRP separando la selección de estrategia de la
/// orquestación de ciclo de vida en `execute()`.
extension _CoordinatorPlanning on AutomationCoordinator {
  AutomationResult _resultFromGoverned(
    String executionId,
    GovernanceOutcome outcome,
  ) {
    return switch (outcome) {
      GovernanceDenied(:final reason) => AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.denied,
        reason: 'Gobernanza denegó la acción: ${reason.name}.',
      ),
      GovernanceConfirmation(:final reason) => AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.paused,
        reason: 'Requiere confirmación: ${reason.name}.',
      ),
      GovernanceMoreEvidence(:final reason) => AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.noPlan,
        reason: 'Evidencia insuficiente: ${reason.name}.',
      ),
      GovernanceClarification(:final reason) => AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.paused,
        reason: 'Requiere clarificación: ${reason.name}.',
      ),
      GovernanceApproved() => AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.failed,
        reason: 'Estado de gobernanza inesperado.',
      ),
    };
  }

  /// Construye un plan directo `reply_notification` si hay capacidad observada.
  ({List<ToolCall>? plan, AutomationResult? terminal}) _resolveReplyCapability(
    String executionId,
    AutomationOptions? options,
  ) {
    final cap = options?.replyCapability;
    if (cap == null) return (plan: null, terminal: null);
    if (!cap.isUsable || (options?.replyText?.trim().isEmpty ?? true)) {
      return (
        plan: null,
        terminal: AutomationResult(
          executionId: executionId,
          status: AutomationResultStatus.failed,
          reason: 'capacidad de respuesta observada inválida',
        ),
      );
    }
    return (
      plan: [
        ToolCall(
          tool: 'reply_notification',
          args: {
            'key': cap.notificationKey,
            'text': options!.replyText!,
            'actionIndex': cap.actionIndex,
            'remoteInputKey': cap.remoteInputResultKey,
            'contextFingerprint': cap.contextFingerprint,
            'postTime': cap.observedAt,
            'incomingEventId': options.incomingEventId,
          },
        ),
      ],
      terminal: null,
    );
  }

  /// Resuelve un flujo exacto del catálogo y enriquece args de WhatsApp.
  List<ToolCall>? _resolveCatalogPlan(
    AutomationGoal goal,
    _CoordinatorMetrics m,
  ) {
    final known = _catalog?.forGoal(goal.text);
    if (known == null || known.steps.isEmpty) return null;
    m.runExpectation = goal.expectation ?? known.expectation;
    m.outputProvesGoal = known.outputProvesGoal;
    return known.steps.map((s) => _enrichWhatsAppStep(s, goal.text)).toList();
  }

  ToolCall _enrichWhatsAppStep(ToolCall step, String goalText) {
    const waTools = {
      'whatsapp.contacts',
      'whatsapp.send_message',
      'whatsapp.open_chat',
      'whatsapp.share_file',
    };
    if (!waTools.contains(step.tool)) return step;
    final intent = WhatsAppIntentParser.parse(goalText);
    if (intent == null) return step;

    final targetTool = switch (intent.action) {
      WhatsAppAction.shareFile => 'whatsapp.share_file',
      WhatsAppAction.sendMessage => 'whatsapp.send_message',
      WhatsAppAction.openChat => 'whatsapp.open_chat',
      WhatsAppAction.findContact => step.tool,
    };
    final extra = Map<String, Object?>.of(step.args ?? {});
    if (intent.contact.isNotEmpty) {
      extra[targetTool == 'whatsapp.contacts' ? 'query' : 'contact'] =
          intent.contact;
    }
    if (targetTool == 'whatsapp.share_file') {
      if (intent.filePath?.isNotEmpty ?? false) extra['path'] = intent.filePath!;
      if (intent.message?.isNotEmpty ?? false) extra['caption'] = intent.message!;
    } else if ((intent.message?.isNotEmpty ?? false) &&
        (targetTool == 'whatsapp.send_message' ||
            targetTool == 'whatsapp.open_chat')) {
      extra['text'] = intent.message!;
      if (targetTool == 'whatsapp.send_message') extra['autoSend'] = true;
    }
    return ToolCall(
      tool: targetTool,
      args: extra,
      selector: step.selector,
      text: step.text,
    );
  }

  /// Prioriza RemoteInput para intenciones de respuesta antes de abrir GUI.
  Future<({List<ToolCall>? plan, AutomationResult? terminal})>
      _resolveReplyCandidateFirst(
    String executionId,
    AutomationGoal goal,
    AutomationOptions? options,
    _CoordinatorMetrics m,
  ) async {
    final cf = _candidateFirst;
    if (cf == null || !ReplyIntentVocabulary.matches(goal.text)) {
      return (plan: null, terminal: null);
    }
    final replyFirst = await cf.plan(goal.text, authority: options?.authority);
    if (replyFirst is CandidatePlanResolved &&
        replyFirst.call.tool == 'reply_notification') {
      m.runExpectation = replyFirst.expectation;
      m.selectionMode = replyFirst.selectionMode.name;
      m.koogInvoked = replyFirst.koogInvoked;
      m.candidateCount = replyFirst.candidateCount;
      return (plan: [replyFirst.call], terminal: null);
    }
    if (replyFirst is CandidatePlanGoverned) {
      final outcome = replyFirst.outcome;
      if (outcome is GovernanceDenied &&
          outcome.reason == GovernanceReason.outsideIntent) {
        return (
          plan: null,
          terminal: AutomationResult(
            executionId: executionId,
            status: AutomationResultStatus.denied,
            reason: options?.authority != null
                ? 'Regla automática: la notificación ya no es contestable (sin RemoteInput activo).'
                : 'La notificación de la conversación ya no es contestable (sin RemoteInput activo). No se abre la app por GUI.',
          ),
        );
      }
      return (plan: null, terminal: _resultFromGoverned(executionId, outcome));
    }
    if (options?.authority != null) {
      return (
        plan: null,
        terminal: AutomationResult(
          executionId: executionId,
          status: AutomationResultStatus.failed,
          reason:
              'Regla automática: sin RemoteInput grounded para responder. No se abre la app por GUI.',
        ),
      );
    }
    return (plan: null, terminal: null);
  }
}
