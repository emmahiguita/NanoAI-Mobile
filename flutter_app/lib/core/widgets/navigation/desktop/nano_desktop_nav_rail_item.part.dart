// nano_desktop_nav_rail_item.part.dart — Ítem compacto animado del Rail PC (< 195 líneas).
part of 'nano_desktop_nav_rail.dart';

class _DesktopRailItem extends StatefulWidget {
  const _DesktopRailItem({
    required this.entry,
    required this.expanded,
    required this.colors,
  });

  final _DesktopRailEntry entry;
  final bool expanded;
  final NanoColors colors;

  @override
  State<_DesktopRailItem> createState() => _DesktopRailItemState();
}

class _DesktopRailItemState extends State<_DesktopRailItem> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final e = widget.entry;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final dur = reduced ? Duration.zero : NanoMotionDurations.quick;

    final bgColor = e.selected
        ? c.accent.withValues(alpha: isLight ? 0.14 : 0.20)
        : (_hovered
              ? c.onSurface.withValues(alpha: isLight ? 0.055 : 0.08)
              : Colors.transparent);
    final borderColor = e.selected
        ? c.accent.withValues(alpha: isLight ? 0.35 : 0.45)
        : (_hovered
              ? c.outlineVariant.withValues(alpha: isLight ? 0.45 : 0.28)
              : Colors.transparent);
    final fgColor = e.selected
        ? c.accent
        : (_hovered ? c.onSurface : c.onSurfaceVariant);

    final dragHint = e.workspaceTool == null
        ? ''
        : ' · Arrastra al espacio de trabajo';
    final tooltipMsg = e.shortcut != null
        ? '${e.label} (${e.shortcut})$dragHint'
        : '${e.label}$dragHint';

    final railItem = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
      child: Tooltip(
        message: tooltipMsg,
        preferBelow: false,
        waitDuration: const Duration(milliseconds: 250),
        child: MouseRegion(
          cursor: e.workspaceTool == null
              ? SystemMouseCursors.click
              : SystemMouseCursors.grab,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: e.onTap,
            child: AnimatedScale(
              scale: reduced
                  ? 1.0
                  : (_pressed ? 0.94 : (_hovered ? 1.03 : 1.0)),
              duration: reduced ? Duration.zero : NanoMotionDurations.press,
              curve: NanoMotionCurves.press,
              child: AnimatedContainer(
                duration: dur,
                curve: NanoMotionCurves.emphasized,
                height: 36,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.expanded ? 8 : 0,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor, width: 0.85),
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    AnimatedContainer(
                      duration: dur,
                      curve: NanoMotionCurves.emphasized,
                      width: e.selected ? 3 : 0,
                      height: e.selected ? 16 : 0,
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    if (widget.expanded)
                      LayoutBuilder(
                        builder: (_, box) {
                          // Evita RenderFlex overflow durante los primeros frames de 52px -> 178px.
                          if (box.maxWidth < 96) {
                            return Center(
                              child: Icon(
                                e.selected ? e.activeIcon : e.icon,
                                size: 17.5,
                                color: fgColor,
                              ),
                            );
                          }
                          return Padding(
                            padding: const EdgeInsets.only(left: 7),
                            child: Row(
                              children: [
                                Icon(
                                  e.selected ? e.activeIcon : e.icon,
                                  size: 16,
                                  color: fgColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    e.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11.5,
                                      fontWeight: e.selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: fgColor,
                                    ),
                                  ),
                                ),
                                if (e.shortcut != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.onSurface.withValues(
                                        alpha: isLight ? 0.06 : 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      e.shortcut!,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: c.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      )
                    else
                      Center(
                        child: Icon(
                          e.selected ? e.activeIcon : e.icon,
                          size: 17.5,
                          color: fgColor,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final workspaceTool = e.workspaceTool;
    if (workspaceTool == null) return railItem;
    return Draggable<DesktopWorkspaceTool>(
      data: workspaceTool,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      ignoringFeedbackSemantics: true,
      feedback: _buildDesktopRailDragFeedback(c, e),
      childWhenDragging: Opacity(opacity: 0.38, child: railItem),
      child: railItem,
    );
  }
}
