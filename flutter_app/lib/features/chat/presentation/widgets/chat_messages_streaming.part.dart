part of 'chat_messages.dart';

/// Parsea negritas inline (`**...**`) en fragmentos asentados durante el streaming.
List<InlineSpan> _parseSettledBoldSpans(String input, Color baseColor) {
  final spans = <InlineSpan>[];
  final regex = RegExp(r'\*\*(.*?)\*\*');
  var lastIndex = 0;
  for (final match in regex.allMatches(input)) {
    if (match.start > lastIndex) {
      spans.add(
        TextSpan(
          text: input.substring(lastIndex, match.start),
          style: TextStyle(color: baseColor),
        ),
      );
    }
    spans.add(
      TextSpan(
        text: match.group(1),
        style: TextStyle(color: baseColor, fontWeight: FontWeight.w700),
      ),
    );
    lastIndex = match.end;
  }
  if (lastIndex < input.length) {
    spans.add(
      TextSpan(
        text: input.substring(lastIndex),
        style: TextStyle(color: baseColor),
      ),
    );
  }
  return spans;
}

/// Burbuja activa de generación streaming con ancho estable y estado vivo.
///
/// Separa el razonamiento (`<think>`/`<thought>`) de la respuesta principal y
/// conserva el indicador visual incluso mientras el modelo razona antes de emitir
/// el primer carácter de respuesta.
class StreamingBubble extends StatelessWidget {
  const StreamingBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final parsed = parseThought(text);
    final thought = parsed.thought;
    final response = parsed.response;

    return Padding(
      padding: const EdgeInsets.only(bottom: NanoSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: ThinkingIndicator(),
            )
          else ...[
            if (thought != null && thought.trim().isNotEmpty) ...[
              ModelReasoningBlock(thought: thought, initiallyExpanded: true),
              const SizedBox(height: NanoSpacing.sm),
            ],
            if (response.trim().isNotEmpty)
              NanoAnimatedStreamingText(text: response)
            else if (thought != null)
              const Align(
                alignment: Alignment.centerLeft,
                child: ThinkingIndicator(),
              )
            else
              NanoAnimatedStreamingText(text: text),
          ],
        ],
      ),
    );
  }
}
