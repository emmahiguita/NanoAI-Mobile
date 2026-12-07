// QUÉ HACE: Distribuye herramientas en paneles visibles y admite pestañas soltadas.
// CÓMO FUNCIONA: Limita columnas por ancho y conserva una instancia de cada herramienta abierta.
// POR QUÉ EXISTE: Habilita trabajo simultáneo sin clonar estado ni estrechar la interfaz sin límite.
part of 'nano_desktop_split_workspace.dart';

extension _NanoDesktopSplitPanes on NanoDesktopSplitWorkspace {
  /// Construye columnas visibles y convierte el área en destino de arrastre de pestañas.
  Widget _buildWorkspacePanes({
    required BuildContext context,
    required NanoDesktopWorkspaceState ws,
    required List<DesktopWorkspaceTool> tools,
    required int maxPanes,
    required NanoColors colors,
    required bool isLight,
    required NanoDesktopWorkspaceNotifier notifier,
  }) => DragTarget<DesktopWorkspaceTool>(
    onWillAcceptWithDetails: (details) =>
        details.data != primaryTool &&
        details.data != ws.activeTab &&
        !ws.parallelTools.contains(details.data) &&
        tools.length < maxPanes,
    onAcceptWithDetails: (details) =>
        notifier.showParallelPane(details.data, maxPanes: maxPanes),
    builder: (context, candidates, _) {
      final hovering = candidates.isNotEmpty;
      return Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final count = tools.length;
              final maxCols = (constraints.maxWidth / 240).floor().clamp(1, 4);
              final cols = count <= maxCols
                  ? count
                  : ((count == 4 && maxCols >= 2) ? 2 : maxCols);
              final rows = (count / cols).ceil().clamp(1, 3);
              final cw = ws.colWeights.length == cols
                  ? ws.colWeights
                  : List<double>.filled(cols, 1.0 / cols);
              final rw = ws.rowWeights.length == rows
                  ? ws.rowWeights
                  : List<double>.filled(rows, 1.0 / rows);
              final colX = <double>[0];
              for (var c = 0; c < cols; c++) {
                colX.add(colX.last + constraints.maxWidth * cw[c]);
              }
              final rowY = <double>[0];
              for (var r = 0; r < rows; r++) {
                rowY.add(rowY.last + constraints.maxHeight * rw[r]);
              }
              return Stack(
                fit: StackFit.expand,
                children: [
                  for (final tool in ws.openTabs)
                    _toolSlot(
                      context,
                      tool,
                      tools,
                      cols: cols,
                      colX: colX,
                      rowY: rowY,
                      colors: colors,
                      isLight: isLight,
                      notifier: notifier,
                    ),
                  for (var c = 1; c < cols; c++)
                    Positioned(
                      left: colX[c] - 6, top: 0, bottom: 0, width: 12,
                      child: NanoResizeHandle(
                        axis: Axis.horizontal,
                        thickness: 12,
                        onDelta: (dx) => constraints.maxWidth > 0
                            ? notifier.resizeGridColumn(c - 1, cols, dx / constraints.maxWidth)
                            : null,
                        onReset: notifier.resetGridWeights,
                      ),
                    ),
                  for (var r = 1; r < rows; r++)
                    Positioned(
                      top: rowY[r] - 6, left: 0, right: 0, height: 12,
                      child: NanoResizeHandle(
                        axis: Axis.vertical,
                        thickness: 12,
                        onDelta: (dy) => constraints.maxHeight > 0
                            ? notifier.resizeGridRow(r - 1, rows, dy / constraints.maxHeight)
                            : null,
                        onReset: notifier.resetGridWeights,
                      ),
                    ),
                ],
              );
            },
          ),
          if (hovering)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: isLight ? 0.10 : 0.18),
                    border: Border.all(color: colors.accent, width: 2),
                  ),
                  child: Center(
                    child: Text(
                      'Suelta para mostrar en mosaico',
                      style: TextStyle(fontWeight: FontWeight.w700, color: colors.onSurface),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  /// Conserva cada herramienta abierta, aunque el ancho actual oculte su columna/celda.
  Widget _toolSlot(
    BuildContext context,
    DesktopWorkspaceTool tool,
    List<DesktopWorkspaceTool> visibleTools, {
    required int cols,
    required List<double> colX,
    required List<double> rowY,
    required NanoColors colors,
    required bool isLight,
    required NanoDesktopWorkspaceNotifier notifier,
  }) {
    final index = visibleTools.indexOf(tool);
    final isVisible = index >= 0;
    final col = isVisible ? index % cols : 0;
    final row = isVisible ? index ~/ cols : 0;
    return Positioned(
      key: ValueKey(tool),
      left: colX[col],
      top: rowY[row],
      width: (colX[col + 1] - colX[col]).clamp(0.0, double.infinity),
      height: (rowY[row + 1] - rowY[row]).clamp(0.0, double.infinity),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: isVisible ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : NanoMotionDurations.standard,
        curve: NanoMotionCurves.emphasized,
        builder: (context, opacity, child) => Opacity(
          opacity: opacity,
          child: Visibility(
            visible: isVisible,
            maintainState: true,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        child: _buildToolPane(
          context,
          tool,
          showPaneHeader: visibleTools.length > 1,
          isParallel: isVisible && tool != visibleTools.first,
          colors: colors,
          isLight: isLight,
          notifier: notifier,
          primaryTool: primaryTool,
        ),
      ),
    );
  }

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
