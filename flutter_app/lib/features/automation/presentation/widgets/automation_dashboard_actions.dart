// automation_dashboard_actions.dart — Estructura visual adaptativa de Automatización.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../automation_visual_theme.dart';
import '../dashboard/automation_inbox_card.dart';
import '../dashboard/automation_tools_grouped_card.dart';
import '../dashboard/nano_workspace_resources.dart';
import 'automation_adaptive_surface.dart';
import 'automation_agent_triple_cards.dart';

/// Bloque de acciones y secciones del panel de Automatización con soporte horizontal.
///
/// 1. Qué hace: Orquesta el banner 16:9 de mensajería, la lista de agentes y herramientas.
/// 2. Para qué sirve: Ofrece navegación adaptativa (1 columna vertical, 2 columnas en apaisado).
/// 3. Cómo funciona: En apaisado divide la vista en 2 columnas equilibradas evitando distorsión.
/// 4. Entradas y salidas: Callbacks para mensajería, agentes, herramientas y estados de reglas.
/// 5. Dependencias: [AutomationInboxCard], [AutomationAgentTripleCards], [AutomationToolsGroupedCard].
/// 6. Estado modificado: No muta estado propio; delega acciones a los controladores de feature.
/// 7. Errores controlados: Evita estiramiento desproporcionado del banner 16:9 en pantallas anchas.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Automation (disposición adaptativa).
class QuickAutomationActions extends ConsumerWidget {
  const QuickAutomationActions({
    super.key,
    required this.onRun,
    this.onMessagesTap,
    this.onSettingsTap,
    this.onRulesTap,
    this.onBusinessTap,
    this.onPersonalAgentTap,
    this.onMcpTap,
    this.onModelsTap,
    this.onAiWebTap,
    this.onBrowserTap,
    this.onChatTap,
    this.onTerminalTap,
    this.onWhatsAppWebTap,
    this.suppressSuggestions = false,
    this.isW4bActive = false,
    this.activeRulesCount = 0,
    this.businessProductsCount = 0,
    this.modeLabel = 'Manual',
  });

  final void Function(String) onRun;
  final bool suppressSuggestions;
  final bool isW4bActive;
  final int activeRulesCount;
  final int businessProductsCount;
  final String modeLabel;
  final VoidCallback? onMessagesTap, onSettingsTap, onRulesTap;
  final void Function(BuildContext)? onBusinessTap, onPersonalAgentTap;
  final VoidCallback? onMcpTap, onModelsTap;
  final VoidCallback? onAiWebTap,
      onBrowserTap,
      onChatTap,
      onTerminalTap,
      onWhatsAppWebTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = AutomationVisual.of(context);

    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    final dividerColor = visual.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    Widget buildToolDivider() => Divider(
      height: dividerThickness,
      thickness: dividerThickness,
      indent: 44,
      endIndent: 4,
      color: dividerColor,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Usa el ancho real disponible (soporta tablet vertical, web y escritorio)
        // en lugar de Orientation.landscape, evitando columnas comprimidas < 600dp.
        final twoColumns = constraints.maxWidth >= NanoBreakpoints.compactMax;
        final isDesktop = constraints.maxWidth >= NanoBreakpoints.mediumMax;
        if (twoColumns) {
          final gap = isDesktop ? 28.0 : 20.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: isDesktop ? 10 : 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onMessagesTap != null) ...[
                      AutomationInboxCard(onTap: onMessagesTap!),
                      SizedBox(height: isDesktop ? 18 : 14),
                    ],
                    AutomationAdaptiveSurface(
                      visual: visual,
                      child: AutomationAgentTripleCards(
                        onPersonalTap: onPersonalAgentTap != null
                            ? () => onPersonalAgentTap!(context)
                            : null,
                        onBusinessTap: onBusinessTap != null
                            ? () => onBusinessTap!(context)
                            : null,
                        onModelsTap: onModelsTap,
                        onManageTap: onRulesTap ?? onSettingsTap,
                        isW4bActive: isW4bActive,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                flex: isDesktop ? 12 : 10,
                child: AutomationAdaptiveSurface(
                  visual: visual,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSectionHeader('Herramientas', visual),
                      const SizedBox(height: 6),
                      const NanoWorkspaceResources(),
                      buildToolDivider(),
                      AutomationToolsGroupedCard(
                        onMcpTap: onMcpTap,
                        onAiWebTap: onAiWebTap,
                        onChatTap: onChatTap,
                        onWhatsAppWebTap: onWhatsAppWebTap,
                        onBrowserTap: onBrowserTap,
                        onTerminalTap: onTerminalTap,
                        onSettingsTap: onSettingsTap,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onMessagesTap != null) ...[
              AutomationInboxCard(onTap: onMessagesTap!),
              const SizedBox(height: 8),
            ],
            AutomationAgentTripleCards(
              onPersonalTap: onPersonalAgentTap != null
                  ? () => onPersonalAgentTap!(context)
                  : null,
              onBusinessTap: onBusinessTap != null
                  ? () => onBusinessTap!(context)
                  : null,
              onModelsTap: onModelsTap,
              onManageTap: onRulesTap ?? onSettingsTap,
              isW4bActive: isW4bActive,
            ),
            const SizedBox(height: 8),
            _buildSectionHeader('Herramientas', visual),
            const SizedBox(height: 3),
            const NanoWorkspaceResources(),
            buildToolDivider(),
            AutomationToolsGroupedCard(
              onMcpTap: onMcpTap,
              onAiWebTap: onAiWebTap,
              onChatTap: onChatTap,
              onWhatsAppWebTap: onWhatsAppWebTap,
              onBrowserTap: onBrowserTap,
              onTerminalTap: onTerminalTap,
              onSettingsTap: onSettingsTap,
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, AutomationVisualPalette visual) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          height: 1.3,
          color: visual.text,
        ),
      ),
    );
  }
}
