// business_folder_actions.dart
//
// QUÉ HACE:
// Acciones CRUD para la gestión de carpetas comerciales en la biblioteca de Nano:
// creación, renombrado y eliminación recursiva de carpetas y su contenido.
//
// CÓMO FUNCIONA:
// - Delega los modales de texto a `showBusinessLibraryTextDialog` para que el
//   `TextEditingController` viva dentro de la ruta modal y se libere en `State.dispose()`.
// - Traduce errores técnicos a mensajes claros en español sin filtrar rutas ni excepciones.
//
// POR QUÉ:
// Aplica SRP (SOLID), evita use-after-dispose durante el cierre del modal y mantiene < 200 líneas.

import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';
import '../widgets/nano_glass_dialog.dart';
import '../widgets/nano_metallic_button.dart';
import 'business_library_dialog_helpers.dart';

final class BusinessFolderActions {
  BusinessFolderActions._();

  /// Diálogo con diseño iOS Glass para crear una nueva carpeta comercial.
  static Future<void> createFolder({
    required BuildContext context,
    required BusinessDocumentLibrary library,
    required String business,
    required Future<void> Function() onCreated,
  }) async {
    final name = await showBusinessLibraryTextDialog(
      context: context,
      title: 'Nueva carpeta',
      subtitle: 'Organiza tus catálogos y documentos en Nano',
      icon: Icons.create_new_folder_rounded,
      hint: 'Ej. Promociones 2026',
      confirmLabel: 'Crear',
      confirmIcon: Icons.add_rounded,
    );

    if (name == null || name.isEmpty) return;
    try {
      await library.createFolder(business, name);
      await onCreated();
    } on Object catch (error) {
      debugPrint('BusinessFolderActions.createFolder error: $error');
      if (context.mounted) {
        showBusinessLibraryError(
          ScaffoldMessenger.of(context),
          friendlyBusinessLibraryError(error, 'No se pudo crear la carpeta.'),
        );
      }
    }
  }

  /// Diálogo con diseño iOS Glass para renombrar una carpeta existente.
  static Future<void> renameFolder({
    required BuildContext context,
    required BusinessDocumentLibrary library,
    required String business,
    required String oldName,
    required Future<void> Function() onRenamed,
  }) async {
    final newName = await showBusinessLibraryTextDialog(
      context: context,
      title: 'Renombrar carpeta',
      subtitle: 'Modifica el nombre de la carpeta seleccionada',
      icon: Icons.drive_file_rename_outline_rounded,
      hint: 'Nuevo nombre',
      initialValue: oldName,
      confirmLabel: 'Guardar',
      confirmIcon: Icons.check_rounded,
    );

    if (newName == null || newName.isEmpty || newName == oldName) return;
    try {
      await library.renameFolder(business, oldName, newName);
      await onRenamed();
    } on Object catch (error) {
      debugPrint('BusinessFolderActions.renameFolder error: $error');
      if (context.mounted) {
        showBusinessLibraryError(
          ScaffoldMessenger.of(context),
          friendlyBusinessLibraryError(error, 'No se pudo renombrar la carpeta.'),
        );
      }
    }
  }

  /// Diálogo de confirmación con diseño iOS Glass para eliminar una carpeta.
  static Future<void> deleteFolder({
    required BuildContext context,
    required BusinessDocumentLibrary library,
    required String business,
    required String folderName,
    required Future<void> Function() onDeleted,
  }) async {
    final colors = Theme.of(context).colorScheme;
    final confirmed = await NanoGlassDialog.show<bool>(
      context: context,
      title: 'Eliminar carpeta',
      icon: Icons.delete_sweep_rounded,
      iconColor: colors.error,
      content: Text(
        '¿Deseas eliminar la carpeta «$folderName» y todos los archivos dentro de ella?',
        style: TextStyle(
          fontSize: 13,
          color: colors.onSurfaceVariant,
          height: 1.4,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        NanoMetallicButton(
          label: 'Cancelar',
          style: NanoMetallicButtonStyle.subtle,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
        NanoMetallicButton(
          label: 'Eliminar',
          icon: Icons.delete_outline_rounded,
          style: NanoMetallicButtonStyle.danger,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
      ],
    );
    if (confirmed != true) return;
    try {
      await library.deleteFolder(business, folderName);
      await onDeleted();
    } on Object catch (error) {
      debugPrint('BusinessFolderActions.deleteFolder error: $error');
      if (context.mounted) {
        showBusinessLibraryError(
          ScaffoldMessenger.of(context),
          friendlyBusinessLibraryError(error, 'No se pudo eliminar la carpeta.'),
        );
      }
    }
  }
}
