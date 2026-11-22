import 'package:flutter/material.dart';
import '../../../../core/theme/nano_motion_expressions.dart';

/// QUÉ: organiza campos de edición sin fijar alturas ni orientación del equipo.
/// CÓMO: una columna estrecha con espaciado vertical M3 y dos columnas cuando el ancho lo permite.
/// POR QUÉ: evita campos pegados en vertical y aprovecha el ancho en horizontal.
class AdaptivePersonalFields extends StatelessWidget {
  const AdaptivePersonalFields({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      if (constraints.maxWidth < 560) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              NanoFieldFocusFrame(child: children[i]),
            ],
          ],
        );
      }
      final width = (constraints.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          for (final child in children)
            SizedBox(width: width, child: NanoFieldFocusFrame(child: child)),
        ],
      );
    },
  );
}
