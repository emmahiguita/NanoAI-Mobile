import 'package:flutter/material.dart';

/// Etiqueta común para estados y metadatos; mantiene el texto neutro en ambos temas.
class NanoStatusBadge extends StatelessWidget {
  const NanoStatusBadge({
    super.key,
    required this.label,
    this.indicatorColor,
    this.compact = false,
  });

  final String label;
  final Color? indicatorColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (indicatorColor != null) ...[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: indicatorColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            fontFamily: 'Inter',
            color: indicatorColor ?? scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
