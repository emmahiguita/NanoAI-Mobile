// automation_tools_desktop_grid.part.dart — Grilla Bento de 2 columnas para Herramientas en PC (< 195 líneas).
part of 'automation_tools_grouped_card.dart';

class _DesktopToolEntry {
  const _DesktopToolEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
}

/// Grilla Bento de 2 columnas con tarjetas interactivas Liquid Glass para aprovechar el ancho en PC.
class _AutomationToolsDesktopGrid extends StatelessWidget {
  const _AutomationToolsDesktopGrid({
    required this.entries,
    required this.visual,
  });

  final List<_DesktopToolEntry> entries;
  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final cols = constraints.maxWidth >= 1040
            ? 4
            : (constraints.maxWidth >= 680 ? 3 : 2);
        final cardWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final entry in entries)
                SizedBox(
                  width: cardWidth,
                  child: _DesktopToolBentoCard(entry: entry, visual: visual),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DesktopToolBentoCard extends StatefulWidget {
  const _DesktopToolBentoCard({required this.entry, required this.visual});

  final _DesktopToolEntry entry;
  final AutomationVisualPalette visual;

  @override
  State<_DesktopToolBentoCard> createState() => _DesktopToolBentoCardState();
}

class _DesktopToolBentoCardState extends State<_DesktopToolBentoCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.visual;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final active = widget.entry.onTap != null;
    return MouseRegion(
      cursor: active ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: active ? (_) => setState(() => _pressed = true) : null,
        onTapUp: active ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.entry.onTap,
        child: AnimatedScale(
          scale: reduced ? 1.0 : (_pressed ? NanoPressResponse.scaleDown : 1.0),
          duration: reduced ? Duration.zero : NanoMotionDurations.press,
          curve: NanoMotionCurves.press,
          child: AnimatedContainer(
            duration: reduced ? Duration.zero : NanoMotionDurations.quick,
            curve: NanoMotionCurves.emphasized,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _hovered
                  ? v.accent.withValues(alpha: v.isDark ? 0.14 : 0.08)
                  : v.surface.withValues(alpha: v.isDark ? 0.55 : 0.78),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _hovered
                    ? v.accent.withValues(alpha: 0.55)
                    : v.line.withValues(alpha: 0.55),
                width: _hovered ? 1.0 : 0.7,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: v.accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(widget.entry.icon, size: 15, color: v.accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: v.text,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        widget.entry.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.8,
                          height: 1.24,
                          color: v.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
