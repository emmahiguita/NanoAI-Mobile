// business_document_actions.dart
//
// QUÉ HACE:
// Acciones CRUD para la gestión de archivos individuales en la biblioteca de Nano:
// compartir múltiples archivos, renombrar documentos y eliminarlos de forma segura.
//
// CÓMO FUNCIONA:
// - Despliega modales NanoGlassDialog con `actionsBuilder` (contexto modal correcto)
//   y libera cada `TextEditingController` en `finally`.
// - Traduce errores técnicos a mensajes claros en español sin exponer rutas ni excepciones.
//
// POR QUÉ:
// Previene fugas de controladores, cierres en el Navigator equivocado y fugas de rutas (< 190 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../application/nano_share_coordinator.dart';
import '../../domain/nano_share_payload.dart';
import '../../engine/business/business_document_library.dart';
import '../widgets/nano_glass_dialog.dart';
import '../widgets/nano_metallic_button.dart';
import 'business_library_dialog_helpers.dart';

final class BusinessDocumentActions {
  BusinessDocumentActions._();

  /// Comparte uno o múltiples documentos mediante el despachador nativo o NanoContactPicker.
  static Future<void> share({
    required BuildContext context,
    required List<BusinessDocument> documents,
  }) async {
    if (documents.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final xFiles = documents
          .map((doc) => XFile(doc.file.path, name: doc.name))
          .toList();
      if (documents.length == 1 && context.mounted) {
        final doc = documents.first;
        await NanoShareCoordinator.showPicker(
          context: context,
          payload: NanoSharePayload(
            title: doc.name,
            text: '📄 Documento compartido desde Nano: ${doc.name}',
            type: NanoShareContentType.document,
            mediaFile: xFiles.first,
          ),
        );
      } else {
        await SharePlus.instance.share(ShareParams(files: xFiles));
      }
    } on Object catch (error) {
      debugPrint('BusinessDocumentActions.share error: $error');
      showBusinessLibraryError(messenger, 'No se pudo compartir el documento.');
    }
  }

  /// Diálogo con diseño iOS Glass para renombrar un archivo existente.
  static Future<void> rename({
    required BuildContext context,
    required BusinessDocumentLibrary library,
    required BusinessDocument document,
    required Future<void> Function() onRenamed,
  }) async {
    final newName = await showBusinessLibraryTextDialog(
      context: context,
      title: 'Renombrar archivo',
      subtitle: 'Ingresa el nuevo nombre para este archivo',
      icon: CupertinoIcons.pencil,
      hint: 'Nombre del archivo',
      initialValue: document.name,
      confirmLabel: 'Guardar',
      confirmIcon: Icons.check_rounded,
    );

    if (newName == null || newName.isEmpty || newName == document.name) return;
    try {
      await library.renameDocument(document, newName);
      await onRenamed();
    } on Object catch (error) {
      debugPrint('BusinessDocumentActions.rename error: $error');
      if (context.mounted) {
        showBusinessLibraryError(
          ScaffoldMessenger.of(context),
          friendlyBusinessLibraryError(error, 'No se pudo renombrar el archivo.'),
        );
      }
    }
  }

  /// Diálogo de confirmación con diseño iOS Glass para eliminar un archivo.
  static Future<void> delete({
    required BuildContext context,
    required BusinessDocumentLibrary library,
    required BusinessDocument document,
    required Future<void> Function() onDeleted,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final colors = Theme.of(context).colorScheme;
    final confirmed = await NanoGlassDialog.show<bool>(
      context: context,
      title: 'Eliminar archivo',
      icon: CupertinoIcons.trash,
      iconColor: colors.error,
      content: Text(
        '¿Deseas eliminar «${document.name}» de forma permanente?',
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
          icon: CupertinoIcons.trash,
          style: NanoMetallicButtonStyle.danger,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
      ],
    );
    if (confirmed != true) return;
    try {
      await library.delete(document);
      await onDeleted();
    } on Object catch (error) {
      debugPrint('BusinessDocumentActions.delete error: $error');
      showBusinessLibraryError(
        messenger,
        friendlyBusinessLibraryError(error, 'No se pudo eliminar el archivo.'),
      );
    }
  }
}
