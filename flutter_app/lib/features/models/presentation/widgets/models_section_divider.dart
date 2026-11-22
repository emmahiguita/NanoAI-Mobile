// QUÉ: encabezado de sección sobrio, sin barras de acento decorativas.
// CÓMO: texto legible que puede envolver y un separador del tema.
// POR QUÉ: conserva la jerarquía y el recuento sin cortar títulos en teléfonos.
import 'package:flutter/material.dart';

class ModelsSectionDivider extends StatelessWidget {
  final String label;
  const ModelsSectionDivider({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 5),
          Divider(
            height: dividerThickness,
            thickness: dividerThickness,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ],
      ),
    );
  }
}
