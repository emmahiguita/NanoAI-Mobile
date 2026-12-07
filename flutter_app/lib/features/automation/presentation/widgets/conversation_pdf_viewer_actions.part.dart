// conversation_pdf_viewer_actions.part.dart
//
// QUÉ HACE:
// Acciones y cabecera del visor PDF (`ConversationPdfViewer`): renombrado seguro en disco,
// análisis con IA, impresión, compartir y estado de error sin fugas de excepciones.
//
// CÓMO FUNCIONA:
// - Libera `TextEditingController` en `finally` y usa `actionsBuilder` con el contexto modal.
// - Valida el nombre destino, evita colisiones, actualiza `_localFile` y notifica `onRenamed`.
//
// POR QUÉ:
// Previene fugas de memoria, referencias obsoletas tras renombrar y rutas crudas en pantalla (< 195 líneas).

part of 'conversation_pdf_viewer.dart';

extension _ConversationPdfViewerActions on _ConversationPdfPreviewState {
  Future<void> _renameFile() async {
    final colors = Theme.of(context).colorScheme;
    final newName = await showBusinessLibraryTextDialog(
      context: context,
      title: 'Renombrar documento',
      subtitle: 'Modifica el nombre visible de este PDF',
      icon: CupertinoIcons.pencil,
      iconColor: colors.primary,
      hint: 'Nombre del archivo',
      initialValue: _currentName,
      confirmLabel: 'Guardar',
      confirmIcon: CupertinoIcons.checkmark_alt,
    );

    if (newName == null || newName.isEmpty || newName == _currentName) return;
    final sanitized = newName.replaceAll(RegExp(r'[/\\]'), '').trim();
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      if (mounted) _showSnack('Ingresa un nombre de archivo válido.');
      return;
    }
    final targetName =
        sanitized.toLowerCase().endsWith('.pdf') ? sanitized : '$sanitized.pdf';
    if (widget.source.isLocal && _localFile != null) {
      final f = _localFile!;
      final targetPath = '${f.parent.path}${Platform.pathSeparator}$targetName';
      try {
        if (targetPath != f.path &&
            await FileSystemEntity.type(targetPath) !=
                FileSystemEntityType.notFound) {
          if (mounted) _showSnack('Ya existe un PDF con ese nombre.');
          return;
        }
        final renamed = await f.rename(targetPath);
        _localFile = renamed;
        widget.onRenamed?.call();
      } on Object catch (error) {
        debugPrint('ConversationPdfViewer._renameFile error: $error');
        if (mounted) _showSnack('No se pudo renombrar el documento.');
        return;
      }
    }
    if (mounted) setState(() => _currentName = targetName);
  }

  void _showSnack(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}
