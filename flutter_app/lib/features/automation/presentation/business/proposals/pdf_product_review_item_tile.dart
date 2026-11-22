// pdf_product_review_item_tile.dart
//
// QUÉ HACE:
// Tarjeta individual para mostrar y seleccionar una propuesta de producto extraída de PDF.
//
// CÓMO FUNCIONA:
// - Checkbox de selección, nombre sugerido, detalle de procedencia y precio formateado.
//
// POR QUÉ:
// Mantiene los componentes desacoplados y con menos de 100 líneas (SOLID).

library;

import 'package:flutter/material.dart';
import '../../../engine/business/proposals/pdf_product_proposal.dart';

class PdfProductReviewItemTile extends StatelessWidget {
  final PdfProductProposal item;
  final ValueChanged<bool> onToggle;

  const PdfProductReviewItemTile({
    super.key,
    required this.item,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : scheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isSelected
              ? accent
              : (isDark ? Colors.white10 : scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: item.isSelected,
            activeColor: accent,
            onChanged: (val) => onToggle(val ?? false),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.suggestedName,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.suggestedDetails,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '\$${item.suggestedPrice}',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
