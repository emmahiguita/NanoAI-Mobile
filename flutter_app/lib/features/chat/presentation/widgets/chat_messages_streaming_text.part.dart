part of 'chat_messages.dart';

/// Componente visual de texto en streaming con estela cromática activa (Color Trail).
///
/// Renderiza el texto en generación aplicando un degradado dinámico en los últimos
/// caracteres emitidos. Si detecta bloques de código (` ``` `) o tablas Markdown (`|`),
/// conmuta automáticamente a [AdaptiveMarkdownRenderer] para que las tablas se
/// presenten responsivas desde el primer instante sin romper la sintaxis.
class NanoAnimatedStreamingText extends StatelessWidget {
  const NanoAnimatedStreamingText({
    super.key,
    required this.text,
    this.trailLength = 28,
  });

  final String text;
  final int trailLength;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Conmuta a AdaptiveMarkdownRenderer si hay bloques de código o tablas GFM
    if (text.contains('```') || MarkdownBlockParser.containsTable(text)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdaptiveMarkdownRenderer(
            data: text,
            selectable: false,
            styleSheet: _buildChatMarkdownStyleSheet(context, isUser: false),
          ),
          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerLeft,
            child: StreamingCursor(),
          ),
        ],
      );
    }

    final spans = _buildTrailSpans(context, colors, reduceMotion);

    return Text.rich(
      TextSpan(children: spans),
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        height: 1.45,
        letterSpacing: -0.1,
        color: colors.onSurface,
        fontWeight: FontWeight.w400,
      ),
    );
  }

  /// Construye los spans dividiendo entre texto asentado y estela cromática dinámica.
  List<InlineSpan> _buildTrailSpans(
    BuildContext context,
    NanoColors colors,
    bool reduceMotion,
  ) {
    if (text.isEmpty) {
      return const [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: StreamingCursor(),
        ),
      ];
    }

    if (reduceMotion || text.length <= 2) {
      return [
        TextSpan(text: text),
        const WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: EdgeInsets.only(left: 3),
            child: StreamingCursor(),
          ),
        ),
      ];
    }

    final effectiveTrail = trailLength.clamp(4, text.length);
    final settledLength = text.length - effectiveTrail;
    final settledPart = text.substring(0, settledLength);
    final trailPart = text.substring(settledLength);

    final List<InlineSpan> result = [];

    if (settledPart.isNotEmpty) {
      result.addAll(_parseSettledSpans(settledPart, colors.onSurface));
    }

    final trailLen = trailPart.length;
    for (int i = 0; i < trailLen; i++) {
      final char = trailPart[i];
      final t = (i + 1) / trailLen;

      final Color charColor;
      if (t < 0.45) {
        charColor = Color.lerp(colors.onSurface, colors.primary, t / 0.45)!;
      } else {
        charColor = Color.lerp(
          colors.primary,
          colors.accent,
          (t - 0.45) / 0.55,
        )!;
      }

      final List<Shadow> shadows;
      if (t > 0.65) {
        final glowFactor = (t - 0.65) / 0.35;
        shadows = [
          Shadow(
            color: colors.accent.withValues(alpha: glowFactor * 0.55),
            blurRadius: 6 * glowFactor,
          ),
        ];
      } else {
        shadows = const [];
      }

      result.add(
        TextSpan(
          text: char,
          style: TextStyle(
            color: charColor,
            fontWeight: t > 0.75 ? FontWeight.w600 : FontWeight.w400,
            shadows: shadows,
          ),
        ),
      );
    }

    result.add(
      const WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: EdgeInsets.only(left: 3),
          child: StreamingCursor(),
        ),
      ),
    );

    return result;
  }

  /// Parsea negritas inline (sintaxis `**`) para preservar formato en texto asentado.
  List<InlineSpan> _parseSettledSpans(String text, Color baseColor) {
    final List<InlineSpan> spans = [];
    final regex = RegExp(r'\*\*(.*?)\*\*');
    int lastIndex = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: text.substring(lastIndex, match.start),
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

    if (lastIndex < text.length) {
      spans.add(
        TextSpan(
          text: text.substring(lastIndex),
          style: TextStyle(color: baseColor),
        ),
      );
    }
    return spans;
  }
}
