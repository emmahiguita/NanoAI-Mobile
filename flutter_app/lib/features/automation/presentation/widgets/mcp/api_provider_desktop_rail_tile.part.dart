// api_provider_desktop_rail_tile.part.dart — Cabecera y tarjetas del riel lateral para Proveedores API PC (< 195 líneas).
part of 'api_provider_settings_card.dart';

IconData _iconForProvider(ApiProviderKind kind) => switch (kind) {
  ApiProviderKind.local => Icons.computer_rounded,
  ApiProviderKind.openAi => Icons.auto_awesome_rounded,
  ApiProviderKind.anthropic => Icons.psychology_rounded,
  ApiProviderKind.gemini => Icons.stars_rounded,
  ApiProviderKind.deepSeek => Icons.hub_rounded,
  ApiProviderKind.groq => Icons.flash_on_rounded,
  ApiProviderKind.openRouter => Icons.alt_route_rounded,
  ApiProviderKind.openAiCompatible => Icons.dns_rounded,
};

/// Tarjeta resumen del proveedor seleccionado en el panel derecho de escritorio.
Widget _buildProviderHeroBanner(
  ApiProviderConfig config,
  AutomationVisualPalette visual,
) {
  final hostHint = config.provider.defaultBaseUrl.isNotEmpty
      ? config.provider.defaultBaseUrl
      : (config.provider == ApiProviderKind.local
            ? 'Motor local GGUF / llama-server'
            : 'Endpoint personalizado compatible con OpenAI');
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: visual.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: visual.line, width: 0.8),
    ),
    child: Row(
      children: [
        Icon(_iconForProvider(config.provider), color: visual.accent, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                config.provider.label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: visual.text,
                ),
              ),
              Text(
                hostHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: visual.textMuted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DesktopProviderRailTile extends StatefulWidget {
  const _DesktopProviderRailTile({
    required this.kind,
    required this.selected,
    required this.activeInChat,
    required this.visual,
    required this.isDark,
    required this.onTap,
  });

  final ApiProviderKind kind;
  final bool selected, activeInChat, isDark;
  final AutomationVisualPalette visual;
  final VoidCallback? onTap;

  @override
  State<_DesktopProviderRailTile> createState() =>
      _DesktopProviderRailTileState();
}

class _DesktopProviderRailTileState extends State<_DesktopProviderRailTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.visual;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final bg = widget.selected
        ? v.accent.withValues(alpha: widget.isDark ? 0.22 : 0.12)
        : (_hovered ? v.surface.withValues(alpha: 0.7) : Colors.transparent);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: reduced ? Duration.zero : NanoMotionDurations.quick,
            curve: NanoMotionCurves.emphasized,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: widget.selected ? v.accent : v.line.withValues(alpha: 0.5),
                width: widget.selected ? 1.1 : 0.6,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _iconForProvider(widget.kind),
                  size: 18,
                  color: widget.selected ? v.accent : v.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.kind.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight:
                          widget.selected ? FontWeight.w700 : FontWeight.w500,
                      color: v.text,
                    ),
                  ),
                ),
                if (widget.activeInChat)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: v.resolvedColors.success,
                      shape: BoxShape.circle,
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
