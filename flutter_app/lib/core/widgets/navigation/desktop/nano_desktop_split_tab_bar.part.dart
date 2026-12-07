// nano_desktop_split_tab_bar.part.dart — Barra de pestañas individuales del Panel Dual PC (< 130 líneas).
part of 'nano_desktop_split_workspace.dart';

class _WorkspaceTabBar extends ConsumerWidget {
  const _WorkspaceTabBar({
    required this.ws,
    required this.colors,
    required this.isLight,
    required this.notifier,
    required this.primaryTool,
    required this.maxPanes,
  });

  final NanoDesktopWorkspaceState ws;
  final NanoColors colors;
  final bool isLight;
  final NanoDesktopWorkspaceNotifier notifier;
  final DesktopWorkspaceTool? primaryTool;
  final int maxPanes;

  /// Presenta herramientas abiertas, control de zoom y arrastre a columnas paralelas.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zoom = ref.watch(nanoDesktopZoomProvider);
    void setZoom(double next) =>
        ref.read(nanoDesktopZoomProvider.notifier).state = double.parse(
          next.clamp(0.70, 1.35).toStringAsFixed(2),
        );
    final availableToAdd = DesktopWorkspaceTool.values
        .where((t) => !ws.openTabs.contains(t) && t != primaryTool)
        .toList(growable: false);
    // El panel puede estrecharse hasta ~220 px: los controles fijos se ocultan
    // o encogen antes de desbordar, y las pestañas absorben el ancho restante.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final showZoom = width >= 300;
        final compactControls = width < 260;
        return SizedBox(
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  children: [
                    for (final tool in ws.openTabs)
                      _draggableTab(tool, selected: tool == ws.activeTab),
                  ],
                ),
              ),
              if (availableToAdd.isNotEmpty)
                SizedBox.square(
                  dimension: compactControls ? 26 : 30,
                  child: PopupMenuButton<DesktopWorkspaceTool>(
                    tooltip: 'Abrir otra herramienta en pestaña',
                    padding: EdgeInsets.zero,
                    iconSize: compactControls ? 14 : 15,
                    icon: Icon(
                      CupertinoIcons.plus,
                      color: colors.onSurfaceVariant,
                    ),
                    onSelected: notifier.openTool,
                    itemBuilder: (_) => [
                      for (final tool in availableToAdd)
                        PopupMenuItem(
                          value: tool,
                          child: Row(
                            children: [
                              Icon(tool.icon, size: 15, color: colors.accent),
                              const SizedBox(width: 8),
                              Text(
                                tool.label,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (showZoom)
                _DesktopZoomPill(zoom: zoom, colors: colors, onStep: setZoom),
              SizedBox.square(
                dimension: 30,
                child: IconButton(
                  tooltip: 'Cerrar panel dual (Ctrl+\\)',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  style: IconButton.styleFrom(
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: notifier.togglePane,
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
