import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../domain/nano_execution_node.dart';
import '../../domain/nano_execution_types.dart';

/// Tarjeta visual de nodo basada en [GlassSurface] con estilo Liquid Glass.
///
/// Muestra de forma compacta el tipo de nodo (con icono semántico y color de acento),
/// el título de la acción o paso, y un badge con el estado actual.
class NanoExecutionNodeCard extends StatelessWidget {
  const NanoExecutionNodeCard({
    super.key,
    required this.node,
    this.onTap,
    this.width = 170,
  });

  final NanoExecutionNode node;
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = node.type.accentColor;
    final statusColor = node.status.statusColor;

    return GlassSurface(
      width: width,
      radius: 16,
      blur: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      tint: accent.withValues(alpha: 0.08),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(node.type.iconData, size: 14, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  node.type.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            node.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              height: 1.25,
            ),
          ),
          if (node.subtitle != null && node.subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              node.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10,
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.70),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withValues(alpha: 0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.status.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
