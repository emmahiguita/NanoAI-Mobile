// chat_media_modal_helper.dart — Despachador de vistas previas multimedia modales en Chat.
// QUÉ HACE: Abre adjuntos del compositor (fotos, videos, PDFs, audio y texto) en modales
//           interactivos con zoom, reproductor in-app o visor Glass de texto extraído.
// CÓMO FUNCIONA: Reutiliza ConversationMediaViewer (fotos/PDF/video) y showNanoGlassWindow.
// POR QUÉ: Evita duplicar visores multimedia existentes y mantiene los archivos < 200 líneas.
library;

import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:nanoai/features/automation/presentation/widgets/conversation_media_viewer.dart';

/// Coordinador de previsualización modal multimedia para adjuntos del Chat.
abstract final class ChatMediaModalHelper {
  /// Abre el visor modal adecuado según el tipo y archivo real de [attachment].
  static Future<void> previewAttachment(
    BuildContext context,
    ChatAttachment attachment,
  ) async {
    final path = attachment.mediaPath;
    final hasFile = path != null && path.isNotEmpty && File(path).existsSync();

    if (attachment.kind == ChatAttachmentKind.photo && hasFile) {
      ConversationMediaViewer.showPhotoViewer(
        context,
        pathOrUrl: path,
        caption: attachment.name,
        heroTag: 'chat_attach_${attachment.name}',
      );
      return;
    }

    if (attachment.kind == ChatAttachmentKind.video && hasFile) {
      await ConversationMediaViewer.openVideo(
        context,
        path,
        title: attachment.name,
      );
      return;
    }

    if (attachment.name.toLowerCase().endsWith('.pdf') && hasFile) {
      await ConversationMediaViewer.openPdfDocument(
        context,
        pathOrUrl: path,
        title: attachment.name,
      );
      return;
    }

    await _showTextPreviewModal(context, attachment);
  }

  /// Muestra un modal Glass legible con el contenido o metadatos extraídos del adjunto.
  static Future<void> _showTextPreviewModal(
    BuildContext context,
    ChatAttachment attachment,
  ) {
    final icon = switch (attachment.kind) {
      ChatAttachmentKind.photo => CupertinoIcons.photo_fill,
      ChatAttachmentKind.video => CupertinoIcons.videocam_fill,
      ChatAttachmentKind.audio => CupertinoIcons.mic_fill,
      ChatAttachmentKind.document ||
      ChatAttachmentKind.text => CupertinoIcons.doc_text_fill,
    };

    return showNanoGlassWindow<void>(
      context: context,
      builder: (modalContext) {
        final scheme = Theme.of(modalContext).colorScheme;
        final maxHeight = MediaQuery.sizeOf(modalContext).height * 0.65;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        attachment.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(modalContext).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      attachment.content.trim().isEmpty
                          ? 'Sin contenido legible extraído.'
                          : attachment.content,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        height: 1.5,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
