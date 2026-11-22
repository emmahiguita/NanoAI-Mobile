// business_document_csv_viewer.dart
// QUÉ HACE: Visor tabular CSV/TSV minimalista estilo Tailscale con cuadrícula y conmutador a texto sin formato.
// CÓMO FUNCIONA: Parsea delimitadores considerando comillas y alterna entre Table con celdas monospace y vista raw.
// POR QUÉ: Presenta datos tabulares de forma limpia, profesional y bajo 180 líneas.

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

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
  late final List<List<String>> _table = _parse(widget.content, widget.ext);

  /// Parsea CSV/TSV respetando comillas y normaliza el ancho de columnas
  /// para evitar AssertionError en `Table` cuando una fila tiene menos celdas.
  static List<List<String>> _parse(String raw, String ext) {
    final delimiter = ext.toLowerCase() == 'tsv' ? '\t' : (raw.contains(';') && !raw.contains(',') ? ';' : ',');
    final rows = <List<String>>[];
    var maxCols = 0;
    for (final line in const LineSplitter().convert(raw)) {
      if (line.trim().isEmpty) continue;
      final cells = <String>[];
      var inQuotes = false;
      final sb = StringBuffer();
      for (var i = 0; i < line.length; i++) {
        final c = line[i];
        if (c == '"') {
          inQuotes = !inQuotes;
        } else if (c == delimiter && !inQuotes) {
          cells.add(sb.toString().trim());
          sb.clear();
        } else {
          sb.write(c);
        }
      }
      cells.add(sb.toString().trim());
      if (cells.length > maxCols) maxCols = cells.length;
      rows.add(cells);
    }
    for (final row in rows) {
      while (row.length < maxCols) {
        row.add('');
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalRows = _table.length;
    final totalCols = totalRows > 0 ? _table.first.length : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), width: 0.8),
                ),
                child: Text(
                  '$totalCols cols · $totalRows filas',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                  ),
                ),
              ),
              const Spacer(),
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: _rawView,
                children: const {
                  false: Padding(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: Text('Tabla', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                  true: Padding(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: Text('Raw', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                },
                onValueChanged: (v) => v != null ? setState(() => _rawView = v) : null,
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.8),
        Expanded(child: _rawView ? _buildRaw(isDark) : _buildTable(isDark)),
      ],
    );
  }

  Widget _buildRaw(bool isDark) => SingleChildScrollView(
    padding: const EdgeInsets.all(14),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SelectableText(
        widget.content,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 12,
          height: 1.5,
          color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
        ),
      ),
    ),
  );

  Widget _buildTable(bool isDark) {
    if (_table.isEmpty) return const Center(child: Text('Tabla vacía', style: TextStyle(color: Colors.grey)));
    final scheme = Theme.of(context).colorScheme;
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
