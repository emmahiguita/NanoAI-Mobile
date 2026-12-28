// nano_desktop_split_pane_card.part.dart — Cabecera y cuerpo de cada panel paralelo desktop.
//
// QUÉ HACE:
// Renderiza un panel individual de herramienta con su cabecera compacta opcional y botón de cierre.
//
// CÓMO FUNCIONA:
// Se inyecta como extensión de `NanoDesktopSplitWorkspace` y delega el contenido en `_buildWorkspaceTool`.
//
// POR QUÉ EXISTE:
// Mantiene `nano_desktop_split_panes.part.dart` por debajo del límite estricto de 200 líneas (SRP).
part of 'nano_desktop_split_workspace.dart';

extension _NanoDesktopSplitPaneCard on NanoDesktopSplitWorkspace {
  /// Mantiene cada vista viva en su columna y permite retirar una vista paralela.
  Widget _buildToolPane(
    BuildContext context,
    DesktopWorkspaceTool tool, {
    required bool showPaneHeader,
    required bool isParallel,
    required NanoColors colors,
    required bool isLight,
    required NanoDesktopWorkspaceNotifier notifier,
    required DesktopWorkspaceTool? primaryTool,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showPaneHeader) ...[
        SizedBox(
          height: 30,
          child: Row(
            children: [
              const SizedBox(width: 8),
              Icon(tool.icon, size: 13, color: colors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tool.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (isParallel)
                IconButton(
                  tooltip: 'Quitar vista paralela',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => notifier.closeParallelPane(tool),
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        Divider(
          height: 1,
          color: colors.outlineVariant.withValues(alpha: isLight ? 0.45 : 0.22),
        ),
      ],
      Expanded(child: _buildWorkspaceTool(context, tool, primaryTool)),
    ],
  );
}
