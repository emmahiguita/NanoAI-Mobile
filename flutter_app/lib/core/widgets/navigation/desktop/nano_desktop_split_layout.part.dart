// QUÉ HACE: Construye el layout adaptativo del workspace Flutter para escritorio.
// CÓMO FUNCIONA: Organiza la vista principal, el divisor y los paneles de herramientas.
// POR QUÉ: Mantiene la geometría del split separada del estado y la barra de pestañas.
part of 'nano_desktop_split_workspace.dart';

extension _NanoDesktopSplitLayout on NanoDesktopSplitWorkspace {
  /// Compone el workspace solo cuando hay ancho de escritorio suficiente.
  Widget _buildSplitLayout(
    BuildContext context,
    WidgetRef ref,
    NanoDesktopWorkspaceState ws,
  ) {
    final visible = ws.isOpen && ws.openTabs.isNotEmpty;
    final notifier = ref.read(nanoDesktopWorkspaceProvider.notifier);
    final colors = NanoThemeExtension.of(context).colors;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        if (totalWidth < NanoBreakpoints.mediumMax) return primary;
        final minPaneWidth = nanoDesktopPaneMinWidth(context);
        final minPanelWidth = minPaneWidth.clamp(220.0, 280.0).toDouble();
        // La vista principal nunca debe quedar por debajo de 420 px (o 45 % en
        // ventanas justas): antes podía reducirse a ~320 px y el navegador
        // perdía la barra de direcciones y la pestaña activa.
        final reservePrimary = 420.0 < totalWidth * 0.45
            ? 420.0
            : totalWidth * 0.45;
        final maxPanelW = (totalWidth - reservePrimary)
            .clamp(minPanelWidth, totalWidth * 0.88)
            .toDouble();
        final panelWidth = visible
            ? (totalWidth * ws.splitRatio)
                  .clamp(minPanelWidth, maxPanelW)
                  .toDouble()
            : 0.0;
        // El mosaico visual usa 240 dp como mínimo; conservarlo aquí evita
        // anunciar más celdas de las que la cuadrícula puede direccionar.
        final cols = (panelWidth / 240.0).floor().clamp(1, 4).toInt();
        final usableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 720.0;
        final rows = ((usableHeight - 40) / nanoDesktopPaneMinHeight(context))
            .floor()
            .clamp(1, 3)
            .toInt();
        final maxPanes = (cols * rows)
            .clamp(1, DesktopWorkspaceTool.values.length)
            .toInt();
        final visibleTools = [
          ws.activeTab,
          ...ws.parallelTools.take(maxPanes - 1),
        ];
        final duration = reducedMotion
            ? Duration.zero
            : NanoMotionDurations.standard;
        return _buildSplitRow(
          context: context,
          ws: ws,
          notifier: notifier,
          colors: colors,
          isLight: isLight,
          visible: visible,
          totalWidth: totalWidth,
          panelWidth: panelWidth,
          maxPanes: maxPanes,
          visibleTools: visibleTools,
          duration: duration,
        );
      },
    );
  }

  /// Renderiza el panel principal, el separador y la zona de herramientas.
  Widget _buildSplitRow({
    required BuildContext context,
    required NanoDesktopWorkspaceState ws,
    required NanoDesktopWorkspaceNotifier notifier,
    required NanoColors colors,
    required bool isLight,
    required bool visible,
    required double totalWidth,
    required double panelWidth,
    required int maxPanes,
    required List<DesktopWorkspaceTool> visibleTools,
    required Duration duration,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: DragTarget<DesktopWorkspaceTool>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (details) => notifier.openTool(details.data),
          builder: (context, candidates, _) => Stack(
            fit: StackFit.expand,
            children: [
              primary,
              if (candidates.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(
                          alpha: isLight ? 0.08 : 0.14,
                        ),
                        border: Border.all(color: colors.accent, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          'Suelta para abrir la herramienta en una pestaña',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      _buildNanoDesktopSplitDivider(
        ws: ws,
        notifier: notifier,
        colors: colors,
        isLight: isLight,
        visible: visible,
        totalWidth: totalWidth,
        duration: duration,
      ),
      AnimatedSize(
        alignment: Alignment.centerRight,
        duration: duration,
        curve: NanoMotionCurves.emphasized,
        child: SizedBox(
          width: panelWidth,
          child: visible
              ? ClipRect(
                  child: Material(
                    color: isLight
                        ? colors.surface
                        : colors.backgroundSecondary.withValues(alpha: 0.96),
                    child: _DesktopPanelNavigator(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _WorkspaceTabBar(
                            ws: ws,
                            colors: colors,
                            isLight: isLight,
                            notifier: notifier,
                            primaryTool: primaryTool,
                            maxPanes: maxPanes,
                          ),
                          Divider(
                            height: 1,
                            color: colors.outlineVariant.withValues(
                              alpha: isLight ? 0.45 : 0.22,
                            ),
                          ),
                          Expanded(
                            child: _buildWorkspacePanes(
                              context: context,
                              ws: ws,
                              tools: visibleTools,
                              maxPanes: maxPanes,
                              colors: colors,
                              isLight: isLight,
                              notifier: notifier,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ),
    ],
  );
}
