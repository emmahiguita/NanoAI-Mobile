part of 'terminal_core.dart';

/// Componente console: renderiza la vista interactiva del terminal con soporte
/// de zoom con dos dedos (pellizcar para reducir/ampliar entre 7.5sp y 18.0sp),
/// botones rápidos de escala (`-`/`+`), apertura de enlaces OAuth OSC 8 y
/// acceso directo al Centro de Control de Antigravity CLI en español.
mixin _TerminalConsole on _TerminalStateBase {
  Future<void> _handleTerminalTapDown(
    BuildContext context,
    TapDownDetails details,
  ) async {
    final ansi = _ansi;
    if (ansi == null) return;
    final cell = AnsiMetrics.measure(_termStyle);
    final row = ((details.localPosition.dy - 4) / cell.cellH).floor();
    final col = ((details.localPosition.dx - 4) / cell.cellW).floor();
    if (row >= 0 && row < ansi.rows && col >= 0 && col < ansi.cols) {
      final link = ansi.getCell(row, col).linkUrl;
      if (link != null &&
          (link.startsWith('https://') || link.startsWith('http://'))) {
        await Clipboard.setData(ClipboardData(text: link));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Enlace copiado al portapapeles. Abriendo navegador…',
              ),
              duration: Duration(seconds: 2),
            ),
          );
        }
        final uri = Uri.tryParse(link);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return;
      }
    }
    if (ansi.mouseEnabled) {
      _pty?.writeBytes([27, 91, 77, 32, col + 33, row + 33]);
    }
  }

  /// Ajusta el tamaño de fuente y recalcula en vivo las columnas del PTY.
  void _setZoomFontSize(double nextSize) {
    final target = ((nextSize * 2).round() / 2.0).clamp(7.5, 18.0);
    if ((target - _termFontSize).abs() < 0.2) return;
    setState(() {
      _termFontSize = target;
      _ptyRows = 0;
      _ptyCols = 0;
    });
  }

  @override
  void openAgyControlPanel() => _openAgyControlSheet(context);

  void _openAgyControlSheet(BuildContext context) {
    AgyControlSheet.show(
      context,
      hasActiveSession: AgySessionHelper.hasActiveSession(_baseDir),
      currentFontSize: _termFontSize,
      onChangeFontSize: _setZoomFontSize,
      onRunCommand: (cmd) => executeCommand(cmd),
      onSendPtyBytes: (bytes) => _pty?.writeBytes(bytes),
    );
  }

  Widget _buildHeaderBar(BuildContext context, ColorScheme scheme) {
    final label = _ptyActive
        ? 'Consola · ${_ptyCols > 0 ? "$_ptyCols cols" : "PTY"}'
        : 'Modo comando';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        children: [
          Icon(
            _ptyActive ? Icons.terminal_rounded : Icons.code_rounded,
            size: 15,
            color: scheme.primary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Reducir vista (más columnas)',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () => _setZoomFontSize(_termFontSize - 1.0),
            icon: const Icon(Icons.remove_circle_outline, size: 17),
          ),
          IconButton(
            tooltip: 'Ampliar vista',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            onPressed: () => _setZoomFontSize(_termFontSize + 1.0),
            icon: const Icon(Icons.add_circle_outline, size: 17),
          ),
          const SizedBox(width: 4),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            ),
            onPressed: () => _openAgyControlSheet(context),
            icon: const Icon(Icons.smart_toy_rounded, size: 15),
            label: const Text('Panel Antigravity'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = _termStyle;
    final scheme = Theme.of(context).colorScheme;
    return DefaultTextStyle(
      style: style.copyWith(color: scheme.onSurface),
      child: ColoredBox(
        color: scheme.surface,
        child: LayoutBuilder(
          builder: (context, area) => Column(
            children: [
              if (area.maxHeight >= 110) _buildHeaderBar(context, scheme),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _fn.requestFocus(),
                  onScaleStart: (_) => _pinchBaseFontSize = _termFontSize,
                  onScaleUpdate: (details) {
                    if (details.pointerCount >= 2 ||
                        (details.scale - 1.0).abs() > 0.04) {
                      _setZoomFontSize(_pinchBaseFontSize * details.scale);
                    }
                  },
                  onTapDown: _ansi != null
                      ? (details) => _handleTerminalTapDown(context, details)
                      : null,
                  child: _ansi != null
                      ? LayoutBuilder(
                          builder: (context, box) {
                            _applyPtySize(box.maxWidth, box.maxHeight);
                            return SelectionArea(
                              child: AnsiTerminalView(
                                _ansi!,
                                active: widget.visible,
                              ),
                            );
                          },
                        )
                      : SelectionArea(
                          child: ListenableBuilder(
                            listenable: _controller,
                            builder: (context, _) => ListView.builder(
                              controller: _sc,
                              padding: const EdgeInsets.all(8),
                              itemCount: _lines.length,
                              itemBuilder: (context, i) => Text(
                                _lines[i].text,
                                style: style.copyWith(
                                  color: _lines[i].type == Ln.stderr
                                      ? scheme.error
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              if (_ptyActive && area.maxHeight >= 96)
                TerminalKeysRow(
                  onWriteBytes: (bytes) => _pty?.writeBytes(bytes),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
