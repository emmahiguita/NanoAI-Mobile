part of 'adaptive_markdown_table.dart';

extension _AdaptiveMarkdownTableStackedView on _AdaptiveMarkdownTableState {
  /// Transforma cada fila en una sección vertical legible con encabezado y pares etiqueta/valor.
  Widget _buildStackedView(BuildContext context, double availableWidth) {
    final ext = Theme.of(context).extension<NanoThemeExtension>();
    final colors = ext?.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = widget.isUser
        ? Colors.white
        : (colors?.primary ?? Theme.of(context).colorScheme.primary);
    final onSurfaceColor = widget.isUser
        ? Colors.white
        : (colors?.onSurface ?? Theme.of(context).colorScheme.onSurface);
    final mutedColor = widget.isUser
        ? Colors.white.withValues(alpha: 0.78)
        : (colors?.onSurfaceVariant ??
              Theme.of(context).colorScheme.onSurfaceVariant);
    final borderColor = widget.isUser
        ? Colors.white.withValues(alpha: 0.24)
        : (colors?.outlineVariant.withValues(alpha: 0.42) ??
              Theme.of(context).dividerColor);
    final cardBg = widget.isUser
        ? Colors.white.withValues(alpha: 0.10)
        : (colors?.surfaceVariant.withValues(alpha: isDark ? 0.32 : 0.55) ??
              Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35));

    final headers = widget.table.headers;
    final firstHeaderClean = headers.isNotEmpty
        ? MarkdownTableBlock.cleanCellText(headers.first)
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildModeBar(
          label: 'Vista móvil',
          actionLabel: 'Ver tabla',
          primaryColor: primaryColor,
          mutedColor: mutedColor,
          onToggle: () => setState(() => _forceTabular = true),
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < widget.table.rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Container(
            width: availableWidth,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (firstHeaderClean.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      firstHeaderClean,
                      softWrap: true,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                _buildCellText(
                  widget.table.rows[r].isNotEmpty
                      ? widget.table.rows[r].first
                      : '-',
                  style: (widget.styleSheet.p ?? const TextStyle()).copyWith(
                    color: onSurfaceColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                for (var c = 1; c < widget.table.columnCount; c++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Divider(
                      height: 1,
                      thickness: 0.6,
                      color: borderColor.withValues(alpha: 0.55),
                    ),
                  ),
                  Text(
                    MarkdownTableBlock.cleanCellText(
                      c < headers.length ? headers[c] : 'Campo ${c + 1}',
                    ).toUpperCase(),
                    softWrap: true,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.55,
                      color:
                          widget.styleSheet.tableHead?.color ??
                          Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _buildCellText(
                    c < widget.table.rows[r].length &&
                            widget.table.rows[r][c].trim().isNotEmpty
                        ? widget.table.rows[r][c]
                        : '-',
                    style: (widget.styleSheet.tableBody ??
                            widget.styleSheet.p ??
                            const TextStyle())
                        .copyWith(
                          color: onSurfaceColor,
                          fontSize: 14,
                          height: 1.45,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
