import '../../../core/models/chat_models.dart';

/// Valida lo que el chat puede entregar realmente al motor de texto actual.
/// Una etiqueta de archivo no equivale a haber escuchado o visto su contenido.
abstract final class ChatAttachmentEvidence {
  /// Permite texto extraído y etiquetas reales de ML Kit, cuya descripción
  /// ya explica sus límites. La ruta MNN actual también carga solo texto;
  /// admitir binarios exige primero una capacidad multimedia nativa comprobada.
  static String? unavailableReason(
    List<ChatAttachment> attachments, {
    bool allowRemoteMultimodal = false,
    bool allowVideo = false,
  }) {
    for (final attachment in attachments) {
      switch (attachment.kind) {
        case ChatAttachmentKind.audio:
          if (attachment.content.startsWith('[Transcripción de audio')) {
            break;
          }
          return 'No se pudo transcribir este archivo de audio localmente ni en la nube. '
              'Verifica que contenga voz audible o usa el dictado directo.';
        case ChatAttachmentKind.video:
          if (allowVideo) break;
          return 'Este motor de chat todavía no analiza video. '
              'Adjunta texto o una imagen con observaciones locales disponibles.';
        case ChatAttachmentKind.photo:
          if (allowRemoteMultimodal &&
              (attachment.mediaPath?.trim().isNotEmpty ?? false)) {
            break;
          }
          if (!attachment.content.startsWith('[Observación visual local: ')) {
            return 'La imagen no produjo observaciones visuales utilizables. '
                'Este motor recibe texto y no puede interpretar la foto directamente.';
          }
        case ChatAttachmentKind.text:
        case ChatAttachmentKind.document:
          break;
      }
    }
    return null;
  }
}
