import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../domain/data_models.dart' as dm;
import 'database_table_dialogs.dart';

/// Cuadrícula paginada con un único origen de datos y edición por celda.
class DatabaseDataGrid extends StatefulWidget {
  const DatabaseDataGrid({
    super.key,
    required this.table,
    required this.colors,
    this.onCellEdit,
  });

  final dm.DataTable? table;
  final NanoColors colors;
  final void Function(int rowIndex, int columnIndex, dynamic newValue)?
  onCellEdit;

  @override
  State<DatabaseDataGrid> createState() => _DatabaseDataGridState();
}

class _DatabaseDataGridState extends State<DatabaseDataGrid> {
  var _rowsPerPage = 25;
  late final _TableRows _source = _TableRows(widget.table, widget.colors, _edit)
    ..editable = widget.onCellEdit != null;

  /// Actualiza la fuente paginada y conserva la página al editar una celda.
  @override
  void didUpdateWidget(covariant DatabaseDataGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.table, widget.table) ||
        oldWidget.colors != widget.colors ||
        (oldWidget.onCellEdit == null) != (widget.onCellEdit == null)) {
      _source.update(
        widget.table,
        widget.colors,
        editable: widget.onCellEdit != null,
      );
    }
  }

  /// Libera los listeners del DataTableSource junto con la cuadrícula.
  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  /// Vincula el diálogo a la misma fila y callback con los que se abrió.
  Future<void> _edit(int row, int column) async {
    final table = widget.table;
    final callback = widget.onCellEdit;
    if (table == null || callback == null) return;
    final values = table.rows[row];
    final current = column < values.length
        ? values[column]?.toString() ?? ''
        : '';
    final label = table.columns[column];
    final text = await editTableText(
      context,
      'Editar fila ${row + 1}',
      label,
      initial: current,
    );
    if (mounted &&
        identical(table, widget.table) &&
        text != null &&
        text != current) {
      callback(row, column, text);
    }
  }

  /// Deja los encabezados visibles aun cuando la tabla todavía no tenga filas.
  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    if (table == null || table.columns.isEmpty) {
      return const Center(
        child: Text('Crea una tabla o importa un archivo para empezar.'),
      );
    }
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: PaginatedDataTable(
        key: ValueKey((
          table.name,
          table.columnCount,
          table.rowCount ~/ _rowsPerPage,
        )),
        header: Text(
          '${table.name.replaceAll('_', ' ')} · ${table.rowCount} filas',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        columns: [
          for (final column in table.columns) DataColumn(label: Text(column)),
        ],
        source: _source,
        rowsPerPage: _rowsPerPage,
        availableRowsPerPage: const [25, 50, 100],
        onRowsPerPageChanged: (value) {
          if (value != null) setState(() => _rowsPerPage = value);
        },
        showFirstLastButtons: true,
        showEmptyRows: false,
        headingRowColor: WidgetStatePropertyAll(widget.colors.surfaceVariant),
      ),
    );
  }
}

/// Entrega solo las filas que solicita la página de la cuadrícula.
class _TableRows extends DataTableSource {
  _TableRows(this.table, this.colors, this.onEdit);

  dm.DataTable? table;
  NanoColors colors;
  final void Function(int, int) onEdit;
  bool editable = false;

  /// Refresca las filas y sus callbacks al cambiar la tabla visible.
  void update(
    dm.DataTable? next,
    NanoColors palette, {
    required bool editable,
  }) {
    table = next;
    colors = palette;
    this.editable = editable;
    notifyListeners();
  }

  /// Renderiza valores como texto y expone edición accesible cuando corresponde.
  @override
  DataRow? getRow(int index) {
    final data = table;
    if (data == null || index >= data.rowCount) return null;
    final row = data.rows[index];
    return DataRow.byIndex(
      index: index,
      color: index.isEven ? WidgetStatePropertyAll(colors.surface) : null,
      cells: [
        for (var column = 0; column < data.columnCount; column++)
          DataCell(
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                column < row.length ? (row[column]?.toString() ?? '—') : '—',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            showEditIcon: editable,
            onTap: editable ? () => onEdit(index, column) : null,
          ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => table?.rowCount ?? 0;
  @override
  int get selectedRowCount => 0;
}
