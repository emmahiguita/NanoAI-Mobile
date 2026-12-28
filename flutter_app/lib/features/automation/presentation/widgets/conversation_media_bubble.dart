import 'package:flutter/material.dart';
import '../../domain/incoming_attachment.dart';
import '../messaging_center/messaging_chat_zoom.dart';
import '../automation_visual_theme.dart';
import 'parsed_media_message.dart';
import 'conversation_media_cards.dart';
import 'conversation_youtube_card.dart';
import 'conversation_link_card.dart';
import 'conversation_doc_card.dart';
import 'conversation_media_source.dart';
import 'voice_note_player_card.dart';
import 'view_once_media_card.dart';
import 'unbound_whatsapp_media_card.dart';

export 'parsed_media_message.dart';
export 'conversation_media_cards.dart';
export 'conversation_youtube_card.dart';
export 'conversation_link_card.dart';
export 'conversation_doc_card.dart';

/// Presenta archivos multimedia enriquecidos y texto limpio del mensaje.
/// Vincula archivos locales únicamente a evidencia exacta del mensaje.
class ConversationMediaBubble extends StatelessWidget {
  final String text;
  final bool isInbound;
  final AutomationVisualPalette visual;
  final int? timestampMs;
  final String eventId;
  final List<IncomingAttachment> attachments;
  final bool allowLegacyLocalPaths;
  const ConversationMediaBubble({
    super.key,
    required this.text,
    required this.isInbound,
    required this.visual,
    this.timestampMs,
    this.eventId = '',
    this.attachments = const [],
    this.allowLegacyLocalPaths = false,
  });

  /// Conserva enlaces y medios exactos. Un aviso sin URI ofrece solo la biblioteca.
  @override
  Widget build(BuildContext context) {
    final parsed = ParsedMediaMessage.parse(text);
    final tag = eventId.isNotEmpty
        ? eventId
        : '${timestampMs ?? 0}_${text.hashCode}';
    bool allowed(String value) =>
        allowLegacyLocalPaths || ConversationMediaSource(value).isRemote;
    final images = parsed.images.where(allowed).toSet();
    final videos = parsed.videos.where(allowed).toSet();
    final pdfs = parsed.pdfs.where(allowed).toSet();
    final audios = parsed.audios.where(allowed).toSet();
    final files = parsed.otherFiles.where(allowed).toSet();
    for (final attachment in attachments) {
      if (!attachment.isResolved || parsed.isViewOnce) continue;
      final target = switch (attachment.type) {
        AttachmentType.image => images,
        AttachmentType.video => videos,
        AttachmentType.voice || AttachmentType.audio => audios,
        AttachmentType.document =>
          attachment.mimeType.split(';').first.trim().toLowerCase() ==
                      'application/pdf' ||
                  attachment.localPath!.toLowerCase().endsWith('.pdf')
              ? pdfs
              : files,
      };
      target.add(attachment.localPath!);
    }
    // Conserva como texto cualquier ruta escrita que no procede del sistema.
    final visibleText = [
      if (parsed.cleanText.isNotEmpty) parsed.cleanText,
      if (!allowLegacyLocalPaths)
        ...[
          ...parsed.images,
          ...parsed.videos,
          ...parsed.pdfs,
          ...parsed.audios,
          ...parsed.otherFiles,
        ].where((path) => !allowed(path) && !parsed.cleanText.contains(path)),
    ].join('\n');
    return Column(
      crossAxisAlignment: isInbound
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        // View Once conserva su tratamiento existente; usa solo evidencia exacta archivada del mensaje.
        if (parsed.isViewOnce)
          ViewOnceMediaCard(
            mediaPath: attachments
                    .where((a) =>
                        a.isResolved &&
                        (a.type == AttachmentType.image ||
                            a.type == AttachmentType.video))
                    .firstOrNull
                    ?.localPath ??
                (allowLegacyLocalPaths ? parsed.viewOncePath : null),
            isVideo: parsed.isViewOnceVideo ||
                attachments.any(
                  (a) => a.isResolved && a.type == AttachmentType.video,
                ),
          ),
        for (final (index, image) in images.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ConversationImageCard(
              pathOrUrl: image,
              heroTag: 'media_photo_${tag}_$index',
            ),
          ),
        if (parsed.isPhotoNotification && images.isEmpty && !parsed.isViewOnce)
          const UnboundWhatsAppMediaCard(
            label: 'Foto',
            icon: Icons.photo_outlined,
            mediaKind: 'image',
          ),
        for (final id in parsed.youTubeIds)
          ConversationYouTubeCard(videoId: id),
        for (final video in videos.where(
          (v) => !parsed.youTubeIds.any(v.contains),
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ConversationVideoCard(urlOrPath: video),
          ),
        if (parsed.isVideoNotification && videos.isEmpty && !parsed.isViewOnce)
          const UnboundWhatsAppMediaCard(
            label: 'Vídeo',
            icon: Icons.video_file_outlined,
            mediaKind: 'video',
          ),
        for (final pdf in pdfs) ConversationPdfCard(pathOrUrl: pdf),
        for (final audio in audios)
          VoiceNotePlayerCard(audioPathOrUrl: audio, isInbound: isInbound),
        if (parsed.isAudioNotification && audios.isEmpty && !parsed.isViewOnce)
          const UnboundWhatsAppMediaCard(
            label: 'Audio',
            icon: Icons.audio_file_outlined,
            mediaKind: 'audio',
          ),
        for (final link in parsed.links) ConversationLinkCard(url: link),
        for (final file in files) ConversationFileCard(pathOrUrl: file),
        if (visibleText.isNotEmpty &&
            !parsed.isPhotoNotification &&
            !parsed.isVideoNotification &&
            !parsed.isAudioNotification)
          MessagingChatZoomText(
            child: Text(
              visibleText,
              style: TextStyle(
                color: isInbound ? visual.text : visual.onAccent,
                fontFamily: 'Inter',
                fontFamilyFallback: const ['.SF UI Text', 'Roboto'],
                fontSize: 14,
                height: 1.35,
                letterSpacing: -.2,
              ),
            ),
          ),
      ],
    );
  }
}
