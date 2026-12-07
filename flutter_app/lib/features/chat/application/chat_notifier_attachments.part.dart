part of '../../../core/providers/chat_provider.dart';

// Extensión de ciclo de vida de adjuntos multimedia (fotos, OCR/ML Kit y audio temporal)
// para ChatNotifier, separada de las acciones de sesión y motor (< 199 líneas).
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

extension ChatNotifierAttachments on ChatNotifier {
  /// Añade un adjunto ya construido a la lista activa del compositor.
  /// Limpia archivos temporales desplazados por límite de adjuntos o reemplazo.
  void addAttachment(ChatAttachment attachment) {
    final previous = state.attachments;
    final updated = _msgManager.addAttachment(
      currentAttachments: previous,
      attachment: attachment,
    );
    state = state.copyWith(attachments: updated);
    final keptPaths = {for (final a in updated) a.mediaPath};
    final evicted = previous.where(
      (a) => a.mediaPath != null && !keptPaths.contains(a.mediaPath),
    );
    if (evicted.isNotEmpty) unawaited(_deleteAttachmentMedia(evicted));
  }

  /// Extrae OCR y etiquetas locales antes de adjuntar una foto.
  /// `false` indica que no se obtuvo evidencia utilizable.
  Future<bool> addPhotoAttachment({
    required String name,
    required String path,
    required int sizeBytes,
  }) async {
    final mediaPath = await _copyAttachmentForMnn(path, extension: 'jpg');
    final observation = await _visionAdapter.describe(mediaPath ?? path);
    addAttachment(
      ChatAttachment(
        name: name,
        content:
            observation ??
            '[Imagen capturada: $name]\n'
                'El clasificador visual local no devolvió observaciones; '
                'no se inventó una descripción.',
        kind: ChatAttachmentKind.photo,
        sizeBytes: sizeBytes,
        mediaPath: mediaPath,
      ),
    );
    return observation != null;
  }

  /// Copia el archivo multimedia al caché privado de la app para lectura nativa segura.
  Future<String?> _copyAttachmentForMnn(
    String source, {
    required String extension,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final target = File(
        '${dir.path}/nano_mnn_${DateTime.now().microsecondsSinceEpoch}.$extension',
      );
      await File(source).copy(target.path);
      return target.path;
    } catch (_) {
      return null;
    }
  }

  /// Transcribe el archivo de audio adjuntado con el motor híbrido (Cloud ASR / Whisper FFI).
  Future<void> addAudioAttachment({
    required String name,
    required String path,
    required int sizeBytes,
  }) async {
    final ext = path.contains('.') ? path.split('.').last.toLowerCase() : 'm4a';
    final mediaPath = await _copyAttachmentForMnn(path, extension: ext);
    final transcript = await NanoHybridSttService.instance.transcribeFile(
      File(mediaPath ?? path),
    );
    final clean = transcript?.trim() ?? '';
    addAttachment(
      ChatAttachment(
        name: name,
        content: clean.isNotEmpty
            ? '[Transcripción de audio ($name)]:\n$clean'
            : '[Audio adjuntado: $name]',
        kind: ChatAttachmentKind.audio,
        sizeBytes: sizeBytes,
        mediaPath: mediaPath,
      ),
    );
  }

  /// Elimina la copia temporal cuando el usuario quita un adjunto del compositor.
  void removeAttachment(String name) {
    final removed = state.attachments.where((item) => item.name == name);
    state = state.copyWith(
      attachments: _msgManager.removeAttachment(
        currentAttachments: state.attachments,
        name: name,
      ),
    );
    unawaited(_deleteAttachmentMedia(removed));
  }

  /// Borra únicamente archivos temporales creados por el adaptador en caché.
  /// El video se referencia en su ruta original del usuario: nunca se borra.
  Future<void> _deleteAttachmentMedia(
    Iterable<ChatAttachment> attachments,
  ) async {
    for (final attachment in attachments) {
      if (attachment.kind == ChatAttachmentKind.video) continue;
      final path = attachment.mediaPath;
      if (path == null || path.isEmpty) continue;
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (error) {
        debugPrint('[chat] no se pudo limpiar adjunto temporal: $error');
      }
    }
  }
}
