import 'package:flutter/material.dart';

import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import '../../application/database_studio_controller.dart';
import 'database_table_dialogs.dart';
import 'database_workspace_tabs.dart';

/// Conecta la tabla original y los resultados de consulta a la misma vista.
class DatabaseWorkspace extends StatelessWidget {
  const DatabaseWorkspace({
    super.key,
    required this.state,
    required this.controller,
    required this.colors,
  });

  final DatabaseStudioState state;
  final DatabaseStudioController controller;
  final NanoColors colors;

  /// Ofrece operaciones de edición solo cuando la cuadrícula tiene filas de origen.
  @override
  Widget build(BuildContext context) {
    final editable = state.editableDisplayTable;
    final isResult = state.queryResult != null;
    return NanoViewportColumn(
      header: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (isResult && state.currentTable != null)
              TextButton.icon(
                onPressed: state.isLoading
                    ? null
                    : () => controller.showSourceTable(),
                icon: const Icon(Icons.table_rows_outlined),
                label: const Text('Volver a la tabla'),
              ),
            if (state.isLocalWorkspace && editable != null) ...[
              TextButton.icon(
                onPressed: () => controller.appendLocalRow(editable),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Añadir fila'),
              ),
              TextButton(
                onPressed: () async {
                  final name = await editTableText(
                    context,
                    'Añadir columna',
                    'Nombre',
                  );
                  if (name != null && context.mounted) {
                    await controller.appendLocalColumn(editable, name);
                  }
                },
                child: const Text('Añadir columna'),
              ),
              TextButton(
                onPressed: editable.isEmpty
                    ? null
                    : () => confirmTableCleanup(context, controller, editable),
                child: const Text('Depurar'),
              ),
            ],
          ],
        ),
      ),
      body: DatabaseWorkspaceTabs(
        table: state.activeDisplayTable,
        colors: colors,
        onCellEdit: editable == null
            ? null
            : (row, col, value) => controller.updateTableCell(
                rowIndex: row,
                columnIndex: col,
                value: value,
                expectedTable: editable,
              ),
      ),
    );
  }
}
