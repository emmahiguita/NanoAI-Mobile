// automation_dashboard_content.dart — Contenido desplazable adaptativo de Automatización.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../../../chat/presentation/widgets/chat_live_voice_bar.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../domain/automation_policy.dart';
import '../../domain/automation_result.dart';
import '../automation_layout.dart';
import 'automation_agent_header.dart';
import 'automation_compact_status.dart';
import 'automation_dashboard_actions.dart';
import 'automation_history_panel.dart';

/// Contenido scrolleable del dashboard de Automatización con protección geométrica de Dock.
///
/// 1. Qué hace: Ensambla cabecera, tarjeta activa/compacta de ejecución y acciones rápidas.
/// 2. Para qué sirve: Ofrece la vista central de automatización asegurando visibilidad total.
/// 3. Cómo funciona: Aplica [SingleChildScrollView] con reserva inferior [kNanoBarScrollReserve]
///    dinámica según orientación para evitar que la última fila quede tapada por el Dock.
/// 4. Entradas y salidas: Recibe ajustes, estado de ejecución, reglas y callbacks de navegación.
/// 5. Dependencias: [AgentAutomationMode], [AutomationResultStatus], [QuickAutomationActions].
/// 6. Estado modificado: No muta estado propio; delega al shell de Riverpod.
/// 7. Errores controlados: Evita colisiones de scroll con la barra de navegación flotante.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Automation (scroll view contenedor).
class AutomationDashboardContent extends StatelessWidget {
  const AutomationDashboardContent({
    super.key,
    required this.agentAutomationMode,
    required this.voiceEnabled,
    required this.running,
    required this.lastStatus,
    required this.lastGoal,
    required this.lastReason,
    required this.conversationActive,
    this.liveAudioLevel,
    this.liveStatusText,
    required this.rulesCount,
    required this.businessProductsCount,
    required this.isW4bActive,
    required this.onPickMode,
    required this.onToggleVoiceOutput,
    required this.onActivateConversation,
    required this.onRunTask,
    required this.onConfirmTask,
    this.onDevTap,
    this.onMessagesTap,
    this.onPersonalAgentTap,
    this.onBusinessTap,
    this.onRulesTap,
    this.onSettingsTap,
    this.onMcpTap,
    this.onModelsTap,
    this.onAiWebTap,
    this.onBrowserTap,
    this.onChatTap,
    this.onTerminalTap,
    this.onWhatsAppWebTap,
  });

  final AgentAutomationMode agentAutomationMode;
  final bool voiceEnabled;
  final bool running;
  final AutomationResultStatus? lastStatus;
  final String lastGoal;
  final String lastReason;
  final bool conversationActive;
  final ValueNotifier<double>? liveAudioLevel;
  final ValueNotifier<String>? liveStatusText;
  final int rulesCount;
  final int businessProductsCount;
  final bool isW4bActive;

  final VoidCallback onPickMode;
  final VoidCallback onToggleVoiceOutput;
  final VoidCallback onActivateConversation;
  final ValueChanged<String> onRunTask;
  final VoidCallback? onConfirmTask;
  final VoidCallback? onDevTap;
  final VoidCallback? onMessagesTap;
  final ValueChanged<BuildContext>? onPersonalAgentTap;
  final ValueChanged<BuildContext>? onBusinessTap;
  final VoidCallback? onRulesTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onMcpTap;
  final VoidCallback? onModelsTap;
  final VoidCallback? onAiWebTap;
  final VoidCallback? onBrowserTap;
  final VoidCallback? onChatTap;
  final VoidCallback? onTerminalTap;
  final VoidCallback? onWhatsAppWebTap;

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    // Reserva inferior para que el scroll libre supere siempre la cápsula flotante compacta.
    final bottomPadding = math.max(
      isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
      MediaQuery.paddingOf(context).bottom + 14.0,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontalPadding = switch (width) {
          < 380 => 14.0,
          < NanoBreakpoints.compactMax => 18.0,
          < NanoBreakpoints.mediumMax => 24.0,
          _ => 32.0,
        };

        final topPadding = width >= NanoBreakpoints.compactMax ? 10.0 : 2.0;

        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            topPadding,
            horizontalPadding,
            bottomPadding,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: AutomationLayout.contentMaxWidthFor(width),
              ),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgentHeaderWidget(
                mode: agentAutomationMode,
                onModeTap: onPickMode,
                onDevTap: onDevTap,
                onVoiceOutputTap: onToggleVoiceOutput,
                isVoiceOutputEnabled: voiceEnabled,
                onConversationTap: onActivateConversation,
                isConversationActive: conversationActive,
                isRunning: running,
                onHistoryTap: () => showAutomationHistory(context),
              ),
              if (conversationActive &&
                  liveAudioLevel != null &&
                  liveStatusText != null) ...[
                const SizedBox(height: NanoSpacing.xs),
                ChatLiveVoiceBar(
                  audioLevel: liveAudioLevel!,
                  statusText: liveStatusText!,
                  isConversationActive: true,
                  onStop: onActivateConversation,
                ),
              ],
              if (running || lastStatus != null) ...[
                const SizedBox(height: NanoSpacing.sm),
                AutomationCompactStatus(
                  goal: lastGoal,
                  running: running,
                  status: lastStatus,
                  reason: lastReason,
                  onConfirm: onConfirmTask,
                ),
              ],
              const SizedBox(height: 6),
              QuickAutomationActions(
                onRun: onRunTask,
                onMessagesTap: onMessagesTap,
                onPersonalAgentTap: onPersonalAgentTap,
                onBusinessTap: onBusinessTap,
                onRulesTap: onRulesTap,
                onSettingsTap: onSettingsTap,
                onMcpTap: onMcpTap,
                onModelsTap: onModelsTap,
                onAiWebTap: onAiWebTap,
                onBrowserTap: onBrowserTap,
                onChatTap: onChatTap,
                onTerminalTap: onTerminalTap,
                onWhatsAppWebTap: onWhatsAppWebTap,
                activeRulesCount: rulesCount,
                businessProductsCount: businessProductsCount,
                isW4bActive: isW4bActive,
                modeLabel: agentAutomationMode.label,
              ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}
