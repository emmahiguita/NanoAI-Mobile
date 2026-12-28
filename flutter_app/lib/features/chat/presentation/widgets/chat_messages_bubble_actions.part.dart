part of 'chat_messages.dart';

extension _MessageBubbleAssistantActions on MessageBubble {
  /// Muestra hasta 3 sugerencias contextuales únicamente cuando el turno las provee.
  ///
  /// Evita mostrar chips repetidos en mensajes antiguos del historial (el caller
  /// pasa lista vacía para todos los mensajes excepto el último turno del asistente).
  Widget _buildAssistantSuggestions() {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final visible = suggestions.take(3).toList(growable: false);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            SuggestionChip(
              label: visible[i],
              onTap: onSuggestionSelected == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onSuggestionSelected!(visible[i]);
                    },
            ),
          ],
        ],
      ),
    );
  }

  /// Controles compactos debajo de cada respuesta (Copiar, Audio/TTS, Regenerar y Menú `...`).
  Widget _buildAssistantActions(BuildContext context, String displayModel) =>
      Wrap(
        spacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!isError) ...[
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(CupertinoIcons.doc_on_doc, size: 14.5),
              tooltip: 'Copiar respuesta',
              onPressed: () async {
                HapticFeedback.lightImpact();
                await Clipboard.setData(ClipboardData(text: text));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text('Respuesta copiada.')),
                  );
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(CupertinoIcons.speaker_2, size: 14.5),
              tooltip: 'Escuchar respuesta (TTS)',
              onPressed: () async {
                HapticFeedback.selectionClick();
                await ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(chatProvider.notifier).speakMessage(text);
              },
            ),
            if (onRetry != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(CupertinoIcons.arrow_clockwise, size: 14.5),
                tooltip: 'Regenerar respuesta',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onRetry!();
                },
              ),
            MessageActions(
              text: text,
              model: displayModel,
              timestamp: timestamp,
              onRetry: onRetry,
              onDelete: onDelete,
            ),
          ],
          if (isError && onRetry != null)
            TextButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                onRetry!();
              },
              icon: const Icon(CupertinoIcons.arrow_clockwise, size: 15),
              label: const Text('Reintentar'),
            ),
        ],
      );
}
