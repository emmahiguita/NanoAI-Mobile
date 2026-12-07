// business_document_csv_viewer.dart
// QUÉ HACE: Visor tabular CSV/TSV minimalista estilo Tailscale con cuadrícula y conmutador a texto sin formato.
// CÓMO FUNCIONA: Parsea delimitadores considerando comillas y alterna entre Table con celdas monospace y vista raw.
// POR QUÉ: Presenta datos tabulares de forma limpia, profesional y bajo 180 líneas.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'business_csv_parser.dart';

/// Visor interactivo y minimalista para hojas tabulares CSV y TSV.
class BusinessDocumentCsvViewer extends StatefulWidget {
  const BusinessDocumentCsvViewer({super.key, required this.content, required this.ext});
  final String content, ext;

  @override
  State<BusinessDocumentCsvViewer> createState() => _BusinessDocumentCsvViewerState();
}

class _BusinessDocumentCsvViewerState extends State<BusinessDocumentCsvViewer> {
  static const int _maxTableRows = 250;
  bool _rawView = false;
  late List<List<String>> _table = parseDelimitedTable(widget.content, widget.ext);

  @override
  void didUpdateWidget(covariant BusinessDocumentCsvViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content || oldWidget.ext != widget.ext) {
      _table = parseDelimitedTable(widget.content, widget.ext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalRows = _table.length;
    final totalCols = totalRows > 0 ? _table.first.length : 0;
    final truncated = totalRows > _maxTableRows;
    final summary = truncated
        ? '$totalCols cols · $_maxTableRows/$totalRows filas'
        : '$totalCols cols · $totalRows filas';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.55),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: _rawView,
                children: {
                  false: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(
                      'Tabla',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  true: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(
                      'Raw',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                },
                onValueChanged: (v) => v != null ? setState(() => _rawView = v) : null,
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.8),
        Expanded(child: _rawView ? _buildRaw(scheme) : _buildTable(scheme)),
      ],
    );
  }

  Widget _buildRaw(ColorScheme scheme) => SingleChildScrollView(
    padding: const EdgeInsets.all(14),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SelectableText(
        widget.content,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 12,
          height: 1.5,
          color: scheme.onSurface,
        ),
      ),
    ),
  );

  Widget _buildTable(ColorScheme scheme) {
    if (_table.isEmpty) {
      return Center(
        child: Text(
          'Tabla vacía',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    final border = scheme.outlineVariant.withValues(alpha: 0.45);
    final headerBg = scheme.surfaceContainerHigh;
    final zebraBg = scheme.surfaceContainerLow;
    final baseBg = scheme.surface;
    final visibleRows = _table.length > _maxTableRows ? _maxTableRows : _table.length;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: border, width: 0.7),
          children: [
            for (var r = 0; r < visibleRows; r++)
              TableRow(
                decoration: BoxDecoration(color: r == 0 ? headerBg : (r.isOdd ? zebraBg : baseBg)),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    alignment: Alignment.center,
                    child: Text(
                      r == 0 ? '#' : '$r',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (var c = 0; c < _table[r].length; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: SelectableText(
                        _table[r][c],
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          fontWeight: r == 0 ? FontWeight.w700 : FontWeight.w400,
                          color: r == 0 ? scheme.onSurface : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
