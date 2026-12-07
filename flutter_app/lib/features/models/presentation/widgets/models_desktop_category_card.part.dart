// models_desktop_category_card.part.dart — Tarjeta elevada con contraste claro/oscuro y vista previa en PC (< 195 líneas).
part of 'models_category_grid.dart';

class _DesktopCategoryCard extends StatefulWidget {
  const _DesktopCategoryCard({
    required this.categoryKey,
    required this.models,
    required this.colors,
    required this.onTap,
  });

  final String categoryKey;
  final List<UnifiedModelItem> models;
  final NanoColors colors;
  final VoidCallback onTap;

  @override
  State<_DesktopCategoryCard> createState() => _DesktopCategoryCardState();
}

class _DesktopCategoryCardState extends State<_DesktopCategoryCard> {
  bool _hovered = false;
  bool _pressed = false;

  /// Construye un resumen compacto de los primeros 2 modelos de la categoría.
  String _previewNames() {
    final names = widget.models
        .take(2)
        .map((m) => m.name.replaceAll('.gguf', '').trim())
        .where((n) => n.isNotEmpty)
        .toList();
    if (names.isEmpty) return '';
    final joined = names.join(' · ');
    return widget.models.length > 2 ? '$joined…' : joined;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final rep = widget.models.first;
    final ready = widget.models.where((m) => m.runtimeReady).length;
    final status = ready > 0
        ? '$ready ${ready == 1 ? 'listo' : 'listos'}'
        : (widget.categoryKey == 'local' ? 'Local' : 'Catálogo');
    final preview = _previewNames();

    final cardBg = isLight
        ? (_hovered ? theme.colorScheme.surface : Colors.white)
        : c.surfaceVariant.withValues(alpha: _hovered ? 0.56 : 0.34);
    final borderColor = _hovered
        ? c.accent.withValues(alpha: isLight ? 0.75 : 0.65)
        : c.outlineVariant.withValues(alpha: isLight ? 0.65 : 0.28);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: reduced
              ? 1.0
              : (_pressed ? NanoPressResponse.scaleDown : (_hovered ? 1.012 : 1.0)),
          duration: reduced ? Duration.zero : NanoMotionDurations.press,
          curve: NanoMotionCurves.press,
          child: AnimatedContainer(
            duration: reduced ? Duration.zero : NanoMotionDurations.quick,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: borderColor,
                width: _hovered ? 1.15 : 0.85,
              ),
              boxShadow: isLight
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: _hovered ? 0.07 : 0.035,
                        ),
                        blurRadius: _hovered ? 12 : 7,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: c.accent.withValues(alpha: isLight ? 0.12 : 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        ModelsCategoryStyle.iconFor(widget.categoryKey),
                        size: 15,
                        color: c.accent,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: (ready > 0 ? c.success : c.onSurfaceVariant)
                            .withValues(alpha: isLight ? 0.14 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: ready > 0 ? c.success : c.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  rep.categoryLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ModelsCategoryStyle.descriptionFor(widget.categoryKey),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.8,
                    height: 1.28,
                    color: c.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  preview.isNotEmpty
                      ? '${widget.models.length} ${widget.models.length == 1 ? 'modelo' : 'modelos'} · $preview'
                      : '${widget.models.length} ${widget.models.length == 1 ? 'modelo' : 'modelos'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.2,
                    fontWeight: FontWeight.w600,
                    color: c.onSurfaceVariant.withValues(alpha: 0.78),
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
