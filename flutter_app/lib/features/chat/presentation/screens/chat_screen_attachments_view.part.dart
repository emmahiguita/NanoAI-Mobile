part of 'chat_screen.dart';

// chat_screen_attachments_view.part.dart — Tira multimedia interactiva de adjuntos en compositor.
// QUÉ HACE: Muestra miniaturas reales de fotos o iconos semánticos con apertura modal al tocar.
// CÓMO FUNCIONA: Delega la previsualización en ChatMediaModalHelper (zoom, video, PDF, texto Glass).
// POR QUÉ: Hace que el compositor sea verdaderamente multimedia y verificable (< 130 líneas).

class _AttachmentPillsStrip extends StatelessWidget {
  const _AttachmentPillsStrip({
    required this.attachments,
    required this.onRemove,
  });

  final List<ChatAttachment> attachments;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: attachments.map((att) {
          final photoThumb = _buildLeadingThumb(att, colors);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PressableScale(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ChatMediaModalHelper.previewAttachment(context, att);
                  },
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(7, 4.5, 6, 4.5),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: isDark ? 0.72 : 0.90),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(
                          alpha: isDark ? 0.35 : 0.25,
                        ),
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        photoThumb,
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 130),
                          child: Text(
                            att.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: colors.onSurface,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onRemove(att.name);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 14,
                              color: colors.onSurfaceVariant.withValues(alpha: 0.68),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Muestra miniatura real si es foto local válida o el icono de tipo correspondiente.
  Widget _buildLeadingThumb(ChatAttachment att, NanoColors colors) {
    final path = att.mediaPath;
    if (att.kind == ChatAttachmentKind.photo &&
        path != null &&
        path.isNotEmpty &&
        File(path).existsSync()) {
      return Hero(
        tag: 'chat_attach_${att.name}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(
            File(path),
            width: 22,
            height: 22,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                Icon(CupertinoIcons.photo_fill, size: 14, color: colors.primary),
          ),
        ),
      );
    }
    final kindIcon = switch (att.kind) {
      ChatAttachmentKind.photo => CupertinoIcons.photo_fill,
      ChatAttachmentKind.video => CupertinoIcons.videocam_fill,
      ChatAttachmentKind.audio => CupertinoIcons.mic_fill,
      ChatAttachmentKind.document ||
      ChatAttachmentKind.text => CupertinoIcons.doc_fill,
    };
    return Icon(kindIcon, size: 14, color: colors.primary);
  }
}
