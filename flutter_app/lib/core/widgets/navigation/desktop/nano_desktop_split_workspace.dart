// nano_desktop_split_workspace.dart — Espacio de trabajo dividido con pestañas PC reales (< 130 líneas).
//
// QUÉ HACE:
// Permite acoplar los destinos PC en pestañas o paneles paralelos junto a la vista principal.
//
// CÓMO FUNCIONA:
// Observa `nanoDesktopWorkspaceProvider`, conserva cada pestaña viva mediante `IndexedStack`
// y permite arrastrar herramientas a columnas paralelas con divisor accesible.
//
// POR QUÉ EXISTE:
// Convierte Nano en una estación de trabajo multitarea sin afectar móvil.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/platform/nano_desktop_interaction_layer.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/features/automation/presentation/whatsapp_web/whatsapp_web_screen.dart';
import 'package:nanoai/features/browser/presentation/screens/browser_screen.dart';
import 'package:nanoai/features/chat/presentation/screens/chat_screen.dart';
import 'package:nanoai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:nanoai/features/models/presentation/screens/models_screen.dart';
import 'package:nanoai/features/terminal/presentation/screens/terminal_screen.dart';
import 'package:nanoai/features/settings/presentation/screens/settings_screen.dart';
import 'package:nanoai/features/database/presentation/screens/database_studio_screen.dart';
import 'package:nanoai/features/automation/presentation/screens/mcp_skills_hub_screen.dart';
import 'package:nanoai/features/automation/presentation/document_studio/document_studio_screen.dart';
import 'package:nanoai/features/automation/presentation/business/nano_business_screen.dart';

import 'nano_desktop_workspace_provider.dart';
import 'nano_desktop_responsive_metrics.dart';
import 'nano_resize_handle.dart';

part 'nano_desktop_split_tab_bar.part.dart';
part 'nano_desktop_split_tab_actions.part.dart';
part 'nano_desktop_split_panes.part.dart';
part 'nano_desktop_split_pane_card.part.dart';
part 'nano_desktop_split_tool_builder.part.dart';
part 'nano_desktop_split_layout.part.dart';
part 'nano_desktop_split_divider.part.dart';
part 'nano_desktop_panel_navigator.part.dart';

/// Contenedor dividido de escritorio con pestañas individuales y divisor redimensionable.
class NanoDesktopSplitWorkspace extends ConsumerWidget {
  const NanoDesktopSplitWorkspace({
    super.key,
    required this.primary,
    this.primaryTool,
  });

  final Widget primary;
  final DesktopWorkspaceTool? primaryTool;

  @override
  /// Anima el workspace y delega su composición en la capa de layout desktop.
  Widget build(BuildContext context, WidgetRef ref) =>
      _buildSplitLayout(context, ref, ref.watch(nanoDesktopWorkspaceProvider));
}

/// Control compacto `- 90% +` para escalar el escritorio con ratón además de Ctrl+/Ctrl-.
class _DesktopZoomPill extends StatelessWidget {
  const _DesktopZoomPill({
    required this.zoom,
    required this.colors,
    required this.onStep,
  });

  final double zoom;
  final NanoColors colors;
  final ValueChanged<double> onStep;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Reducir zoom (Ctrl+-)',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        onPressed: () => onStep(zoom - 0.05),
        icon: Icon(
          CupertinoIcons.minus,
          size: 12,
          color: colors.onSurfaceVariant,
        ),
      ),
      InkWell(
        onTap: () => onStep(0.90),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            '${(zoom * 100).round()}%',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: 'Aumentar zoom (Ctrl++)',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        onPressed: () => onStep(zoom + 0.05),
        icon: Icon(
          CupertinoIcons.plus,
          size: 12,
          color: colors.onSurfaceVariant,
        ),
      ),
    ],
  );
}
