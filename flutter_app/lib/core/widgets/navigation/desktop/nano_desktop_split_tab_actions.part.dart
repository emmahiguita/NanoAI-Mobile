// QUÉ HACE: Construye las pestañas arrastrables del workspace de escritorio.
// CÓMO FUNCIONA: Mantiene los controles de mosaico y cierre dentro de cada pestaña.
// POR QUÉ: Separa la vista compacta de la barra para conservar archivos pequeños y legibles.
part of 'nano_desktop_split_workspace.dart';

extension _WorkspaceTabBarActions on _WorkspaceTabBar {
  /// Permite arrastrar una pestaña al mosaico sin desmontar su vista.
  Widget _draggableTab(DesktopWorkspaceTool tool, {required bool selected}) =>
      Tooltip(
        message: 'Arrastra ${tool.label} al panel para verla en paralelo',
        child: Draggable<DesktopWorkspaceTool>(
          data: tool,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          ignoringFeedbackSemantics: true,
          feedback: Material(
            type: MaterialType.transparency,
            child: _tabPill(tool, selected: selected),
          ),
          childWhenDragging: Opacity(
            opacity: 0.32,
            child: _tabPill(tool, selected: selected),
          ),
          child: _tabPill(tool, selected: selected),
        ),
      );

  /// Crea una pestaña seleccionable con texto contrastado en modo oscuro.
  Widget _tabPill(DesktopWorkspaceTool tool, {required bool selected}) {
    final textColor = selected
        ? NanoTextColors.forSurface(
            colors.accent,
            colors.surfaceVariant,
            colors: colors,
          )
        : colors.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => notifier.selectTab(tool),
        child: ConstrainedBox(
          // Tope por pestaña: varias pestañas caben sin solaparse y el
          // nombre se recorta con puntos suspensivos en lugar de desbordar.
          constraints: const BoxConstraints(maxWidth: 156),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: selected
                  ? colors.accent.withValues(alpha: isLight ? 0.14 : 0.20)
                  : colors.surfaceVariant.withValues(
                      alpha: isLight ? 0.45 : 0.25,
                    ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? colors.accent.withValues(alpha: 0.45)
                    : colors.outlineVariant.withValues(alpha: 0.25),
                width: 0.75,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  tool.icon,
                  size: 12.5,
                  color: selected ? textColor : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    tool.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _closeButton(tool),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Cierra la pestaña conservando las demás vistas activas.
  Widget _closeButton(DesktopWorkspaceTool tool) => SizedBox(
    width: 20,
    height: 20,
    child: IconButton(
      tooltip: 'Cerrar ${tool.label}',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 20, height: 20),
      style: IconButton.styleFrom(
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
      ),
      onPressed: () => notifier.closeTab(tool),
      icon: Icon(
        CupertinoIcons.xmark,
        size: 11,
        color: colors.onSurfaceVariant.withValues(alpha: 0.75),
      ),
    ),
  );
}
