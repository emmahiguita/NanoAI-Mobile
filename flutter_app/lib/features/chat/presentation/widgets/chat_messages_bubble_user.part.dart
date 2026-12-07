part of 'chat_messages.dart';

extension _MessageBubbleUserLayout on MessageBubble {
  /// Alinea los mensajes del usuario y mantiene contraste de Markdown y adjuntos.
  Widget _buildUserMessage(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(
        left: 20,
        bottom: 12,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 620),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 9,
          ),
          // En modo claro añade tinte suave y borde fino para separar la burbuja del fondo.
          decoration: BoxDecoration(
            color: isLight
                ? scheme.primaryContainer.withValues(alpha: 0.38)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.outlineVariant.withValues(
                alpha: isLight ? 0.55 : 0.25,
              ),
            ),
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
