// QUÉ: Distribuye dos WebViews en paralelo (lado a lado en horizontal o apilados en vertical) con divisor ajustable.
// CÓMO: Ajusta solo proporciones mediante LayoutBuilder; ninguna superficie WebView se desmonta al arrastrar.
// POR QUÉ: Permite usar 2 pestañas reales simultáneas en teléfonos (vertical/horizontal) y tablets conservando audio y sesión.

import 'package:flutter/material.dart';

class BrowserResizableSplit extends StatefulWidget {
  final Widget left, right;
  const BrowserResizableSplit({
    super.key,
    required this.left,
    required this.right,
  });

  @override
  State<BrowserResizableSplit> createState() => _BrowserResizableSplitState();
}

class _BrowserResizableSplitState extends State<BrowserResizableSplit> {
  static const _dividerThickness = 18.0;
  static const _minimumPaneExtent = 180.0;
  static const _sideBySideBreakpoint = 520.0;
  double _primaryFraction = 0.5;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isSideBySide = constraints.maxWidth >= _sideBySideBreakpoint;
      final totalExtent = isSideBySide
          ? constraints.maxWidth
          : constraints.maxHeight;
      final dividerSize = _dividerThickness.clamp(0.0, totalExtent);
      final available = totalExtent - dividerSize;
      final minFraction = available > 0
          ? (_minimumPaneExtent / available).clamp(0.22, 0.5)
          : 0.5;
      final fraction = _primaryFraction.clamp(minFraction, 1 - minFraction);

      final handle = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => setState(() => _primaryFraction = 0.5),
        onHorizontalDragUpdate: !isSideBySide || available <= 0
            ? null
            : (d) => _dragBy(d.delta.dx, available, minFraction),
        onVerticalDragUpdate: isSideBySide || available <= 0
            ? null
            : (d) => _dragBy(d.delta.dy, available, minFraction),
        child: SizedBox(
          width: isSideBySide ? dividerSize : double.infinity,
          height: isSideBySide ? double.infinity : dividerSize,
          child: Center(
            child: Container(
              width: isSideBySide ? 3 : 42,
              height: isSideBySide ? 42 : 3,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      );

      if (isSideBySide) {
        return Row(
          children: [
            SizedBox(width: available * fraction, child: widget.left),
            handle,
            Expanded(child: widget.right),
          ],
        );
      }
      return Column(
        children: [
          SizedBox(height: available * fraction, child: widget.left),
          handle,
          Expanded(child: widget.right),
        ],
      );
    },
  );

  void _dragBy(double delta, double available, double minFraction) {
    setState(() {
      _primaryFraction = (_primaryFraction + delta / available).clamp(
        minFraction,
        1 - minFraction,
      );
    });
  }
}
