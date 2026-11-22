part of 'chat_messages.dart';

/// Renderizador de escritura en vivo con interpolación suave por cuadro.
///
/// QUÉ HACE:
/// Suaviza la aparición de tokens nuevos avanzando el cursor de texto mediante
/// un `Ticker` vsync con estela monocromática en los caracteres recién revelados.
///
/// CÓMO FUNCIONA:
/// - Cuando llegan bloques grandes de golpe, acelera proporcionalmente para no
///   quedarse atrás respecto al stream real.
/// - Si detecta Markdown estructurado (código, tablas, títulos, listas o citas),
///   renderiza con [AdaptiveMarkdownRenderer] para evitar saltos de layout al cerrar.
/// - Con `MediaQuery.disableAnimationsOf(context)` muestra el texto sin demora.
class NanoAnimatedStreamingText extends StatefulWidget {
  const NanoAnimatedStreamingText({
    super.key,
    required this.text,
    this.trailLength = 18,
  });

  final String text;
  final int trailLength;

  @override
  State<NanoAnimatedStreamingText> createState() =>
      _NanoAnimatedStreamingTextState();
}

class _NanoAnimatedStreamingTextState extends State<NanoAnimatedStreamingText>
    with SingleTickerProviderStateMixin {
  static final _structuredMdRegex = RegExp(
    r'(^|\n)(#{1,6}\s|[-*+]\s|\d+\.\s|>\s|```)|\[[^\]]+\]\([^)]+\)',
  );

  Ticker? _ticker;
  int _revealedLength = 0;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _revealedLength = widget.text.length <= 12 ? widget.text.length : 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncReveal();
  }

  @override
  void didUpdateWidget(covariant NanoAnimatedStreamingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text.length < _revealedLength) {
      _revealedLength = widget.text.length;
    }
    _syncReveal();
  }

  void _syncReveal() {
    final target = widget.text.length;
    if (_reduceMotion || !TickerMode.of(context)) {
      _ticker?.stop();
      if (_revealedLength != target) _revealedLength = target;
      return;
    }
    if (_revealedLength < target) {
      _ticker ??= createTicker(_onTick);
      if (!_ticker!.isActive) _ticker!.start();
    } else {
      _ticker?.stop();
    }
  }

  void _onTick(Duration _) {
    final target = widget.text.length;
    if (!mounted || _revealedLength >= target) {
      _ticker?.stop();
      return;
    }
    final remaining = target - _revealedLength;
    // Avance adaptativo: suave en tokens lentos, rápido en ráfagas largas.
    final step = remaining > 60
        ? (remaining / 8).ceil()
        : (remaining > 18 ? 4 : 2);
    setState(() {
      _revealedLength = (_revealedLength + step).clamp(0, target);
    });
    if (_revealedLength >= target) _ticker?.stop();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final visible = _reduceMotion
        ? widget.text
        : widget.text.substring(
            0,
            _revealedLength.clamp(0, widget.text.length),
          );

    if (visible.isEmpty) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: StreamingCursor(),
      );
    }

    if (visible.contains('```') ||
        MarkdownBlockParser.containsTable(visible) ||
        _structuredMdRegex.hasMatch(visible)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdaptiveMarkdownRenderer(data: visible, selectable: false),
          const SizedBox(height: 4),
          const Align(
            alignment: Alignment.centerLeft,
            child: StreamingCursor(),
          ),
        ],
      );
    }

    return Text.rich(
      TextSpan(children: _buildTrailSpans(visible, colors)),
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        height: 1.46,
        letterSpacing: -0.1,
        color: colors.onSurface,
        fontWeight: FontWeight.w400,
      ),
    );
  }

  /// Construye la estela monocromática decreciente en los caracteres recién emitidos.
  List<InlineSpan> _buildTrailSpans(String visible, NanoColors colors) {
    if (_reduceMotion || visible.length < 4) {
      return [
        TextSpan(text: visible),
        const WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: EdgeInsets.only(left: 3),
            child: StreamingCursor(),
          ),
        ),
      ];
    }

    final effectiveTrail = widget.trailLength.clamp(4, visible.length);
    final settledLen = visible.length - effectiveTrail;
    final settledPart = visible.substring(0, settledLen);
    final trailPart = visible.substring(settledLen);
    final result = <InlineSpan>[];

    if (settledPart.isNotEmpty) {
      result.addAll(_parseSettledBoldSpans(settledPart, colors.onSurface));
    }

    final trailLen = trailPart.length;
    for (var i = 0; i < trailLen; i++) {
      final t = (i + 1) / trailLen;
      final alpha = (1.0 - (t * 0.38)).clamp(0.54, 1.0);
      result.add(
        TextSpan(
          text: trailPart[i],
          style: TextStyle(
            color: colors.onSurface.withValues(alpha: alpha),
            fontWeight: FontWeight.w400,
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
}
