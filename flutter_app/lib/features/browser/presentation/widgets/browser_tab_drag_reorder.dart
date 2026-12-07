import 'package:flutter/material.dart';

/// Permite reordenar una pestaña por arrastre sin cambiar su selección ni su WebView.
class BrowserTabDragReorder extends StatelessWidget {
  const BrowserTabDragReorder({
    super.key,
    required this.index,
    required this.onReorder,
    required this.child,
  });

  final int index;
  final void Function(int oldIndex, int newIndex) onReorder;
  final Widget child;

  /// Inserta la pestaña junto al destino usando la misma transición de estado existente.
  @override
  Widget build(BuildContext context) => DragTarget<int>(
    onWillAcceptWithDetails: (details) => details.data != index,
    onAcceptWithDetails: (details) {
      final newIndex = details.data < index ? index + 1 : index;
      onReorder(details.data, newIndex);
    },
    builder: (context, candidates, _) {
      final hovering = candidates.isNotEmpty;
      return Draggable<int>(
        data: index,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        ignoringFeedbackSemantics: true,
        feedback: Material(
          type: MaterialType.transparency,
          child: SizedBox(width: 180, height: 40, child: child),
        ),
        childWhenDragging: Opacity(opacity: 0.32, child: child),
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: hovering
                  ? Border.all(color: Theme.of(context).colorScheme.primary)
                  : null,
            ),
            child: child,
          ),
        ),
      );
    },
  );
}
