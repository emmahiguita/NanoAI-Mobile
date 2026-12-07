part of 'chat_screen.dart';

extension _ChatScreenProjectAttachment on _ChatScreenState {
  /// Adjunta un proyecto completo como contexto acotado para programar.
  /// Las cotas viven en [ProjectFolderReader]; aquí solo se informa el resultado
  /// real para no prometer archivos que no se incluyeron.
  Future<void> _attachProjectFolder(
    NanoAttachResult picked,
    ChatNotifier notifier,
  ) async {
    try {
      final snapshot = await const ProjectFolderReader().read(picked.path);
      if (snapshot.content.trim().isEmpty) {
        _showHonestError(
          'La carpeta no contiene archivos de código o texto legibles.',
        );
        return;
      }
      notifier.addAttachment(
        ChatAttachment(
          name: '${snapshot.name} (proyecto)',
          content: snapshot.content,
          kind: ChatAttachmentKind.document,
          sizeBytes: snapshot.content.length,
        ),
      );
      if (mounted && snapshot.omittedFiles > 0) {
        _showHonestError(
          'Proyecto con ${snapshot.includedFiles} archivos; '
          '${snapshot.omittedFiles} omitidos por tamaño, tipo o límite.',
        );
      }
    } catch (e) {
      if (mounted) _showHonestError('No se pudo leer la carpeta: $e');
    }
  }
}
