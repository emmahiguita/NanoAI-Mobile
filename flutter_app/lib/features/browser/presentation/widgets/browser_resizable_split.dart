// QUÉ: distribuye dos WebViews en horizontal con un separador ajustable.
// CÓMO: cambia solo sus anchos; ninguna superficie nativa se desmonta.
// POR QUÉ: el modo horizontal aprovecha el ancho y conserva audio/sesión.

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
  static const _dividerWidth = 18.0;
  static const _minimumPaneWidth = 220.0;
  double _leftFraction = 0.5;

  /// El separador conserva espacio para la dirección y el menú de cada pestaña.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final dividerWidth = _dividerWidth.clamp(0.0, constraints.maxWidth);
      final available = constraints.maxWidth - dividerWidth;
      final minFraction = available > 0
          ? (_minimumPaneWidth / available).clamp(0.22, 0.5)
          : 0.5;
      final fraction = _leftFraction.clamp(minFraction, 1 - minFraction);
      return Row(
        children: [
          SizedBox(width: available * fraction, child: widget.left),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () => setState(() => _leftFraction = 0.5),
            onHorizontalDragUpdate: available <= 0
                ? null
                : (details) => setState(() {
                    _leftFraction = (fraction + details.delta.dx / available)
                        .clamp(minFraction, 1 - minFraction);
                  }),
            child: SizedBox(
              width: dividerWidth,
              child: Center(
                child: Container(
                  width: 3,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: widget.right),
        ],
      );
    },
  );
}
