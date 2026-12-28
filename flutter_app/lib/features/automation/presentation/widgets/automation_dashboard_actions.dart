// automation_dashboard_actions.dart — Estructura visual adaptativa de Inicio.
//
// QUÉ HACE:
// Orquesta únicamente las acciones operativas diarias en Inicio:
// el banner del Centro de Mensajería y la lista de accesos diarios (Tienda/Biblioteca,
// Chat IA, Navegador y Estudio de Video en PC).
//
// CÓMO FUNCIONA:
// En pantallas anchas (>= compactMax) divide en 2 columnas equilibradas;
// en móvil vertical apila el banner arriba y los accesos debajo sin duplicar el Dock
// ni exponer perfiles de configuración (Nano Personal / Nano Negocio ahora viven en
// Mensajería y Ajustes).
//
// POR QUÉ EXISTE:
// Mantiene Inicio enfocado en operación diaria y evita duplicar rutas del Dock y Ajustes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../automation_visual_theme.dart';
import '../dashboard/automation_inbox_card.dart';
import '../dashboard/automation_tools_grouped_card.dart';
import 'automation_adaptive_surface.dart';

/// Bloque de acciones operativas del panel de Inicio con diseño adaptativo.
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

    final toolsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader('Espacio de trabajo', visual),
        const SizedBox(height: 6),
        AutomationToolsGroupedCard(
          onChatTap: onChatTap,
          onBrowserTap: onBrowserTap,
          onMcpTap: onMcpTap,
          onWhatsAppWebTap: onWhatsAppWebTap,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= NanoBreakpoints.compactMax;
        final isDesktop = constraints.maxWidth >= NanoBreakpoints.mediumMax;
        if (twoColumns) {
          final gap = isDesktop ? 28.0 : 20.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onMessagesTap != null) ...[
                Expanded(
                  flex: isDesktop ? 10 : 11,
                  child: AutomationInboxCard(onTap: onMessagesTap!),
                ),
                SizedBox(width: gap),
              ],
              Expanded(
                flex: isDesktop ? 12 : 10,
                child: AutomationAdaptiveSurface(
                  visual: visual,
                  child: toolsColumn,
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
              const SizedBox(height: 12),
            ],
            toolsColumn,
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
