part of 'ansi_terminal.dart';

/// Estado de la vista ANSI con parpadeo de cursor aislado y scroll inteligente.
///
/// QUÉ HACE: escucha cambios del buffer [AnsiTerminal], mantiene el auto-scroll
/// al fondo si el usuario no ha subido y gestiona el parpadeo del cursor.
/// CÓMO FUNCIONA: aísla el estado de parpadeo en [_cursorOn] (`ValueNotifier`)
/// para reconstruir únicamente la fila del cursor cada 500 ms en lugar de todo
/// el `ListView.builder`.
/// POR QUÉ: elimina reconstrucciones completas innecesarias y reduce trabajo de
/// layout/pintado en sesiones interactivas largas.
class _AnsiTerminalViewState extends State<AnsiTerminalView>
    with WidgetsBindingObserver {
  bool _foreground = true, _visible = true, _reducedMotion = false;
  Timer? _blink;
  final ValueNotifier<bool> _cursorOn = ValueNotifier<bool>(true);
  ScrollController? _sc;
  bool _wasAtBottom = true;
  bool _pendingScroll = false;

  AnsiTerminal get _term => widget.terminal;

  @override
  void initState() {
    super.initState();
    _sc = ScrollController();
    WidgetsBinding.instance.addObserver(this);
    _term.addListener(_onBufferChange);
  }

  @override
  void didUpdateWidget(covariant AnsiTerminalView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBlink();
    if (!identical(oldWidget.terminal, widget.terminal)) {
      oldWidget.terminal.removeListener(_onBufferChange);
      _term.addListener(_onBufferChange);
    }
  }

  /// Registra si el usuario seguía pegado al fondo antes del siguiente frame.
  void _onBufferChange() {
    final sc = _sc;
    if (sc != null && sc.hasClients) {
      final pos = sc.position;
      _wasAtBottom = pos.maxScrollExtent - pos.pixels < 32;
    }
    _pendingScroll = true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _blink?.cancel();
    _blink = null;
    _term.removeListener(_onBufferChange);
    _cursorOn.dispose();
    _sc?.dispose();
    super.dispose();
  }

  /// El cursor parpadea solo con la pestaña visible, app en primer plano y sin movimiento reducido.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context);
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _syncBlink();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncBlink();
  }

  /// Arranca o detiene el temporizador del cursor sin disparar `setState` global.
  void _syncBlink() {
    _blink?.cancel();
    _blink = null;
    _cursorOn.value = true;
    if (!_foreground || !_visible || !widget.active || _reducedMotion) return;
    _blink = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) _cursorOn.value = !_cursorOn.value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final mono = base.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['monospace'],
      height: 1.15,
    );
    final defFg = mono.color ?? Theme.of(context).colorScheme.onSurface;
    final defaultBg = Theme.of(context).colorScheme.surface;
    final metrics = AnsiMetrics.measure(mono);

    return AnimatedBuilder(
      animation: _term,
      builder: (_, __) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_pendingScroll) return;
          _pendingScroll = false;
          final sc = _sc;
          if (sc != null && sc.hasClients && _wasAtBottom) {
            sc.jumpTo(sc.position.maxScrollExtent);
          }
        });

        final hist = _term.historyLength;
        final totalRows = hist + _term.rows;
        return ListView.builder(
          controller: _sc,
          padding: const EdgeInsets.all(4),
          itemCount: totalRows,
          itemExtent: metrics.cellH,
          itemBuilder: (context, i) {
            if (i < hist) {
              return RepaintBoundary(
                child: _TermLine(
                  cells: _term.historyRow(i),
                  baseStyle: mono,
                  defFg: defFg,
                  defaultBg: defaultBg,
                  lineHeight: metrics.cellH,
                ),
              );
            }
            final r = i - hist;
            final isCursorRow = r == _term.cursorRow && _term.cursorVisible;
            if (!isCursorRow) {
              return RepaintBoundary(
                child: _TermLine(
                  cells: _term.row(r),
                  baseStyle: mono,
                  defFg: defFg,
                  defaultBg: defaultBg,
                  lineHeight: metrics.cellH,
                ),
              );
            }
            return RepaintBoundary(
              child: ValueListenableBuilder<bool>(
                valueListenable: _cursorOn,
                builder: (_, on, __) => _TermLine(
                  cells: _term.row(r),
                  baseStyle: mono,
                  defFg: defFg,
                  defaultBg: defaultBg,
                  cursorCol: on ? _term.cursorCol : null,
                  lineHeight: metrics.cellH,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
