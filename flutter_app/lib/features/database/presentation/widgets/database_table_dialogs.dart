import 'package:flutter/material.dart';

import '../../application/database_studio_controller.dart';
import '../../domain/data_models.dart' as dm;

/// Recoge el esquema inicial y deja la cuadrícula lista para agregar filas.
Future<void> showCreateTable(
  BuildContext context,
  DatabaseStudioController controller,
) async {
  var name = '';
  var labels = '';
  final form = GlobalKey<FormState>();
  final accepted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Nueva tabla'),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nombre'),
                onChanged: (value) => name = value,
                validator: (value) =>
                    RegExp(r'[a-zA-Z0-9_]').hasMatch(value ?? '')
                    ? null
                    : 'Escribe un nombre con letras o números.',
              ),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Columnas',
                  hintText: 'Producto, Cantidad, Precio',
                  helperText: 'Sepáralas con comas o saltos de línea.',
                ),
                minLines: 1,
                maxLines: 4,
                onChanged: (value) => labels = value,
                validator: (value) => _columns(value ?? '').isEmpty
                    ? 'Añade al menos una columna.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState?.validate() == true) {
              Navigator.pop(dialogContext, true);
            }
          },
          child: const Text('Crear'),
        ),
      ],
    ),
  );
  if (accepted == true) {
    await controller.createLocalTable(name, _columns(labels));
  }
}

List<String> _columns(String text) => text
    .split(RegExp(r'[,\n]'))
    .map((name) => name.trim())
    .where((name) => name.isNotEmpty)
    .toList();

/// Solicita un valor sin recortar espacios y deja que la operación lo valide.
Future<String?> editTableText(
  BuildContext context,
  String title,
  String label, {
  String initial = '',
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        autofocus: true,
        initialValue: initial,
        maxLines: 4,
        minLines: 1,
        decoration: InputDecoration(labelText: label),
        onChanged: (text) => value = text,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, value),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}

/// Muestra el efecto de la limpieza antes de permitir guardar cambios.
Future<void> confirmTableCleanup(
  BuildContext context,
  DatabaseStudioController controller,
  dm.DataTable table,
) async {
  try {
    final preview = await controller.previewCleanup(table);
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Depurar tabla'),
        content: Text(
          preview.hasChanges
              ? 'Celdas con espacios recortados: ${preview.trimmedCells}\n'
                    'Filas vacías: ${preview.emptyRows}\n'
                    'Filas duplicadas: ${preview.duplicateRows}\n\n'
                    'Quedarán ${preview.table.rowCount} filas.'
              : 'La tabla no tiene filas vacías, duplicados ni espacios exteriores.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(preview.hasChanges ? 'Cancelar' : 'Cerrar'),
          ),
          if (preview.hasChanges)
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Aplicar'),
            ),
        ],
      ),
    );
    if (confirmed == true) await controller.applyCleanup(table, preview);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo preparar la depuración.')),
      );
    }
  }
}
