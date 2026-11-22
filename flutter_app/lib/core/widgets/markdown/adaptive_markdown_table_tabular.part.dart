part of 'adaptive_markdown_table.dart';

extension _AdaptiveMarkdownTableTabularView on _AdaptiveMarkdownTableState {
  /// Renderiza la tabla horizontal asegurando anchos mínimos por columna sin cortar palabras.
  Widget _buildTabularView(
    BuildContext context,
    double availableWidth,
    double textScale, {
    required bool showModeToggle,
  }) {
    final ext = Theme.of(context).extension<NanoThemeExtension>();
    final colors = ext?.colors;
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
        ? Colors.white.withValues(alpha: 0.28)
        : (colors?.outlineVariant.withValues(alpha: 0.45) ??
              Theme.of(context).dividerColor);

    final colCount = widget.table.columnCount;
    final minWidths = List<double>.generate(
      colCount,
      (c) => widget.table.minimumColumnWidth(c, textScale),
    );
    final sumMin = minWidths.fold<double>(0, (a, b) => a + b);
    final scaleFactor = sumMin > 0 && sumMin < availableWidth
        ? availableWidth / sumMin
        : 1.0;
    final columnWidths = <int, TableColumnWidth>{
      for (var c = 0; c < colCount; c++)
        c: FixedColumnWidth(minWidths[c] * scaleFactor),
    };

    final tableWidget = Table(
      columnWidths: columnWidths,
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      border: TableBorder.all(
        color: borderColor,
        borderRadius: BorderRadius.circular(10),
        width: 0.8,
      ),
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: borderColor.withValues(alpha: 0.16),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          ),
          children: [
            for (var c = 0; c < colCount; c++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: _buildCellText(
                  MarkdownTableBlock.cleanCellText(widget.table.headers[c]),
                  textAlign: widget.table.alignments[c],
                  style: (widget.styleSheet.tableHead ?? const TextStyle())
                      .copyWith(
                        color:
                            widget.styleSheet.tableHead?.color ??
                            Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        height: 1.35,
                      ),
                ),
              ),
          ],
        ),
        for (final row in widget.table.rows)
          TableRow(
            children: [
              for (var c = 0; c < colCount; c++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: _buildCellText(
                    c < row.length && row[c].trim().isNotEmpty ? row[c] : '-',
                    textAlign: widget.table.alignments[c],
                    style: (widget.styleSheet.tableBody ?? const TextStyle())
                        .copyWith(
                          color: onSurfaceColor,
                          fontSize: 13.5,
                          height: 1.42,
                        ),
                  ),
                ),
            ],
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showModeToggle) ...[
          _buildModeBar(
            label: 'Tabla comparativa',
            actionLabel: 'Vista móvil',
            primaryColor: primaryColor,
            mutedColor: mutedColor,
            onToggle: () => setState(() => _forceTabular = false),
          ),
          const SizedBox(height: 6),
        ],
        Scrollbar(
          controller: _horizontalController,
          thumbVisibility: sumMin > availableWidth,
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: tableWidget,
          ),
        ),
      ],
    );
  }

  /// Barra discreta para alternar entre «Vista móvil» (pila) y tabla horizontal.
  Widget _buildModeBar({
    required String label,
    required String actionLabel,
    required Color primaryColor,
    required Color mutedColor,
    required VoidCallback onToggle,
  }) {
    return Row(
      children: [
        Icon(Icons.view_agenda_outlined, size: 13, color: mutedColor),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: mutedColor,
            ),
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Texto de celda con ajuste natural por palabra completa y sin truncado por elipsis.
  Widget _buildCellText(
    String rawText, {
    required TextStyle style,
    TextAlign textAlign = TextAlign.start,
  }) {
    final cleaned = MarkdownTableBlock.cleanCellText(rawText);
    if (widget.selectable) {
      return SelectableText(
        cleaned,
        textAlign: textAlign,
        style: style,
      );
    }
    return Text(
      cleaned,
      softWrap: true,
      textAlign: textAlign,
      style: style,
    );
  }
}
