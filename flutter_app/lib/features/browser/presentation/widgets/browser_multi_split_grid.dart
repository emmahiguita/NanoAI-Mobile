// browser_multi_split_grid.dart — Motor universal de cuadrícula multi-pestaña redimensionable (< 155 líneas).
// QUÉ HACE: Renderiza de 2 hasta 9 pestañas web simultáneas con tiradores arrastrables en cada
//   borde de columna y fila para agrandar o achicar cualquier pestaña fácilmente.
// CÓMO FUNCIONA: Mantiene proporciones vivas `_colWeights` y `_rowWeights`, usa `NanoResizeHandle`
//   con doble clic para igualar, y preserva los WebViews con `ValueKey('split-pane-${tab.id}')`.
// POR QUÉ EXISTE: Permite ajustar libremente cualquier pestaña web en paralelo sin recargar.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_resize_handle.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_resizable_split.dart';

class BrowserMultiSplitGrid extends StatefulWidget {
  const BrowserMultiSplitGrid({
    super.key,
    required this.panes,
    required this.focusedTabId,
    required this.onFocusTab,
    required this.paneBuilder,
  });

  final List<BrowserTabModel> panes;
  final String focusedTabId;
  final ValueChanged<String> onFocusTab;
  final Widget Function(BrowserTabModel tab, bool isActive) paneBuilder;

  /// Máximo funcional de pestañas simultáneas según dimensiones disponibles del viewport.
  static int maxFunctionalPanes(Size size) {
    final cols = (size.width / 240).floor().clamp(1, 4);
    final rows = (size.height / 210).floor().clamp(1, 3);
    return (cols * rows).clamp(2, 9);
  }

  @override
  State<BrowserMultiSplitGrid> createState() => _BrowserMultiSplitGridState();
}

class _BrowserMultiSplitGridState extends State<BrowserMultiSplitGrid> {
  List<double> _colWeights = const [];
  List<double> _rowWeights = const [];

  List<double> _norm(List<double> current, int count) =>
      current.length == count ? current : List<double>.filled(count, 1.0 / count);

  void _resize(bool isCol, int idx, int count, double deltaFraction) {
    final w = List<double>.from(_norm(isCol ? _colWeights : _rowWeights, count));
    if (idx < 0 || idx >= count - 1) return;
    final minW = (0.16).clamp(0.10, 0.45 / count * 2);
    final pair = w[idx] + w[idx + 1];
    w[idx] = (w[idx] + deltaFraction).clamp(minW, pair - minW);
    w[idx + 1] = pair - w[idx];
    setState(() {
      if (isCol) {
        _colWeights = w;
      } else {
        _rowWeights = w;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final panes = widget.panes;
    if (panes.isEmpty) return const SizedBox.shrink();
    if (panes.length == 1) return _wrapPane(context, panes.first, showBorder: false);
    if (panes.length == 2) {
      return BrowserResizableSplit(
        left: _wrapPane(context, panes[0], showBorder: true),
        right: _wrapPane(context, panes[1], showBorder: true),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final count = panes.length;
        final maxCols = (constraints.maxWidth / 240).floor().clamp(1, 4);
        final cols = count <= maxCols
            ? count
            : ((count == 4 && maxCols >= 2) ? 2 : maxCols);
        final rows = (count / cols).ceil().clamp(1, 3);
        final cw = _norm(_colWeights, cols);
        final rw = _norm(_rowWeights, rows);
        final colX = <double>[0];
        for (var c = 0; c < cols; c++) {
          colX.add(colX.last + constraints.maxWidth * cw[c]);
        }
        final rowY = <double>[0];
        for (var r = 0; r < rows; r++) {
          rowY.add(rowY.last + constraints.maxHeight * rw[r]);
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < count; i++)
              Positioned(
                key: ValueKey('grid-pos-${panes[i].id}'),
                left: colX[i % cols],
                top: rowY[i ~/ cols],
                width: (colX[(i % cols) + 1] - colX[i % cols]).clamp(0, double.infinity),
                height: (rowY[(i ~/ cols) + 1] - rowY[i ~/ cols]).clamp(0, double.infinity),
                child: _wrapPane(context, panes[i], showBorder: true),
              ),
            for (var c = 1; c < cols; c++)
              Positioned(
                left: colX[c] - 6, top: 0, bottom: 0, width: 12,
                child: NanoResizeHandle(
                  axis: Axis.horizontal,
                  thickness: 12,
                  onDelta: (dx) => constraints.maxWidth > 0
                      ? _resize(true, c - 1, cols, dx / constraints.maxWidth)
                      : null,
                  onReset: () => setState(() => _colWeights = const []),
                ),
              ),
            for (var r = 1; r < rows; r++)
              Positioned(
                top: rowY[r] - 6, left: 0, right: 0, height: 12,
                child: NanoResizeHandle(
                  axis: Axis.vertical,
                  thickness: 12,
                  onDelta: (dy) => constraints.maxHeight > 0
                      ? _resize(false, r - 1, rows, dy / constraints.maxHeight)
                      : null,
                  onReset: () => setState(() => _rowWeights = const []),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _wrapPane(BuildContext context, BrowserTabModel tab, {required bool showBorder}) {
    final isActive = tab.id == widget.focusedTabId;
    final accent = Theme.of(context).colorScheme.primary;
    return KeyedSubtree(
      key: ValueKey('split-pane-${tab.id}'),
      child: Listener(
        onPointerDown: (_) => widget.onFocusTab(tab.id),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: showBorder && isActive
                ? Border.all(color: accent.withValues(alpha: 0.55), width: 1.5)
                : null,
          ),
          child: widget.paneBuilder(tab, isActive),
        ),
      ),
    );
  }
}
