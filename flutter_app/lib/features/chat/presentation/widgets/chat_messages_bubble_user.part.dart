part of 'chat_messages.dart';

extension _MessageBubbleUserLayout on MessageBubble {
  /// Alinea los mensajes del usuario y mantiene contraste de Markdown y adjuntos.
  Widget _buildUserMessage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(
        left: NanoSpacing.xl,
        bottom: NanoSpacing.lg,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 620),
          padding: const EdgeInsets.symmetric(
            horizontal: NanoSpacing.md,
            vertical: NanoSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: NanoShapes.large,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (attachmentNames.isNotEmpty) ...[
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: NanoSpacing.xs,
                  runSpacing: NanoSpacing.xs,
                  children: [
                    for (final name in attachmentNames)
                      _attachmentName(name, scheme),
                  ],
                ),
                const SizedBox(height: NanoSpacing.xs),
              ],
              AdaptiveMarkdownRenderer(
                data: text,
                selectable: true,
                fitContent: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Los nombres largos se ajustan al ancho sin empujar la burbuja.
  Widget _attachmentName(String name, ColorScheme scheme) => DecoratedBox(
    decoration: BoxDecoration(
      color: scheme.surface,
      borderRadius: NanoShapes.small,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NanoSpacing.sm,
        vertical: NanoSpacing.xs,
      ),
      child: Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
      ),
    ),
  );
}
