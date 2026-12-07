part of 'automation_dashboard.dart';

/// Presentación separada del dueño de ejecución y de sus recursos.
extension _DashboardView on _AutomationDashboardState {
  /// Renderiza la misma barra, tarjetas y callbacks del dashboard; no decide ejecución.
  /// Suscribe únicamente los campos observables en este panel para evitar rebuilds ociosos.
  Widget _buildDashboard(BuildContext context) {
    final (agentMode, voiceEnabled) = ref.watch(
      settingsProvider.select(
        (s) => (s.agentAutomationMode, s.voiceEnabled),
      ),
    );
    final (rulesCount, isW4b) = ref.watch(
      ruleRegistryProvider.select(
        (r) => (
          r.rules.where((rule) => rule.enabled).length,
          r.isWhatsAppRuleActive(MessagingPackage.whatsappBusiness),
        ),
      ),
    );
    final businessProductsCount = ref.watch(
      businessFactsNotifierProvider.select((b) => b.products.length),
    );

    return NanoInputScope(
      scopeId: 'automation',
      controller: _commandController,
      focusNode: _commandFocus,
      clearOnSubmit: false,
      toolContext: _inputContext.value,
      submitLabel: 'Ejecutar',
      onChanged: _updateInputDraft,
      hint: _inputHint,
      toolControls: NanoInputToolControls(
        name: 'WhatsApp',
        asset: 'assets/automation/whatsapp_personal_icon.webp',
        selected: _inputContext.selected,
        onOptions: _openWhatsAppMenu,
        onAdd: _openInputMenu,
        attachmentName: _attachment?.name,
        onRemoveAttachment: _running ? null : _removeAttachment,
        notice: _inputContext.selected && _access.ready != true
            ? 'Accesibilidad necesaria para escribir y enviar'
            : null,
        onConfigure: _access.configure,
      ),
      onSubmit: (t) => _runTask(t),
      onVoice: () => _voiceCtrl.activateVoice(
        onGoalRecognized: (g) => _runTask(g, fromVoice: true),
      ),
      onVoiceConversation: () {
        _voiceCtrl.activateConversation(
          onTurn: (t) => _runTask(t, fromVoice: true, speakResult: false),
        );
      },
      isVoiceConversationActive: _voiceCtrl.conversationActive,
      onAttach: _showInputOptions,
      isGenerating: _running,
      onStop: _running && _activeExecutionId != null ? _stopActiveTask : null,
      child: AutomationDashboardContent(
        agentAutomationMode: agentMode,
        voiceEnabled: voiceEnabled,
        running: _running,
        lastStatus: _lastStatus,
        lastGoal: _lastGoal,
        lastReason: _lastReason,
        conversationActive: _voiceCtrl.conversationActive,
        liveAudioLevel: _voiceCtrl.liveAudioLevel,
        liveStatusText: _voiceCtrl.liveStatusText,
        rulesCount: rulesCount,
        businessProductsCount: businessProductsCount,
        isW4bActive: isW4b,
        onPickMode: () => AutomationDashboardDialogs.pickMode(
          context: context,
          currentMode: agentMode,
          onSelected: (m) =>
              ref.read(settingsProvider.notifier).setAgentAutomationMode(m),
        ),
        onToggleVoiceOutput: () => AutomationVoiceHandler.toggleVoiceOutput(
          settingsNotifier: ref.read(settingsProvider.notifier),
          currentEnabled: voiceEnabled,
          onFeedback: (_) => setState(() {}),
        ),
        onActivateConversation: () {
          _voiceCtrl.activateConversation(
            onTurn: (t) => _runTask(t, fromVoice: true, speakResult: false),
          );
        },
        onRunTask: (goal) => _runTask(goal),
        onConfirmTask: _lastStatus == AutomationResultStatus.paused
            ? () => _runTask(_lastGoal, confirmation: _lastConfirmation)
            : null,
        onDevTap: widget.onDevTap,
        onMessagesTap: widget.onMessagesTap,
        onPersonalAgentTap: widget.onPersonalAgentTap,
        onBusinessTap: widget.onBusinessTap,
        onRulesTap: widget.onRulesTap,
        onSettingsTap: widget.onSettingsTap,
        onMcpTap: () => context.push('/automation/skills-mcp'),
        onModelsTap: () => context.go('/models'),
        onBrowserTap: () => context.go('/browser'),
        onChatTap: () => context.push('/chat'),
        onTerminalTap: () => context.go('/terminal'),
        onWhatsAppWebTap: () => WhatsAppWebScreen.navigateTo(context),
      ),
    );
  }
}
