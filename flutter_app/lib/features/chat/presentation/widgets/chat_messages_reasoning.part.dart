part of 'chat_messages.dart';

class ParsedThoughtText {
  final String? thought;
  final String response;
  const ParsedThoughtText({this.thought, required this.response});
}

ParsedThoughtText parseThought(String text) {
  if (text.isEmpty) return const ParsedThoughtText(response: '');
  final thinkRegex = RegExp(
    r'<(think|thought)>([\s\S]*?)<\/\1>',
    caseSensitive: false,
  );
  final match = thinkRegex.firstMatch(text);
  if (match != null) {
    final thought = match.group(2)?.trim();
    final response =
        (text.substring(0, match.start) + text.substring(match.end)).trim();
    return ParsedThoughtText(thought: thought, response: response);
  }
  final openTagRegex = RegExp(
    r'<(think|thought)>([\s\S]*)$',
    caseSensitive: false,
  );
  final openMatch = openTagRegex.firstMatch(text);
  if (openMatch != null) {
    final thought = openMatch.group(2)?.trim();
    final response = text.substring(0, openMatch.start).trim();
    return ParsedThoughtText(thought: thought, response: response);
  }
  return ParsedThoughtText(response: text);
}

class ModelReasoningBlock extends StatefulWidget {
  const ModelReasoningBlock({
    super.key,
    required this.thought,
    this.initiallyExpanded = false,
  });

  final String thought;
  final bool initiallyExpanded;

  @override
  State<ModelReasoningBlock> createState() => _ModelReasoningBlockState();
}

class _ModelReasoningBlockState extends State<ModelReasoningBlock> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant ModelReasoningBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initiallyExpanded != widget.initiallyExpanded) {
      _expanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    if (widget.thought.trim().isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.codeBlockBg.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.success.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                children: [
                  Icon(
                    Icons.psychology_rounded,
                    size: 15,
                    color: colors.success.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Razonamiento del modelo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.success.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
                    curve: NanoMotionCurves.emphasized,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: colors.onSurface.withValues(alpha: 0.48),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
            curve: NanoMotionCurves.emphasized,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Text(
                      widget.thought.trim(),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11.5,
                        height: 1.45,
                        color: colors.onSurface.withValues(alpha: 0.68),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
