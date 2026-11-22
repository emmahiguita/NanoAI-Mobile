import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../domain/nano_execution_event.dart';
import '../../domain/nano_execution_types.dart';

/// Tarjeta individual para un mensaje o evento dentro del timeline
/// de [NanoAgentSequenceView].
class NanoSequenceStepTile extends StatelessWidget {
  const NanoSequenceStepTile({
    super.key,
    required this.event,
    this.onTap,
  });

  final NanoSequenceMessageEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fromColor = event.fromType.accentColor;
    final toColor = event.toType.accentColor;
    final statusColor = event.status.statusColor;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GlassSurface(
        radius: 14,
        blur: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        tint: toColor.withValues(alpha: 0.05),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ParticipantChip(type: event.fromType, color: fromColor),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.40),
                  ),
                ),
                _ParticipantChip(type: event.toType, color: toColor),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  event.status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              event.label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
              ),
            ),
            if (event.detail != null && event.detail!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                event.detail!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.65),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParticipantChip extends StatelessWidget {
  const _ParticipantChip({required this.type, required this.color});

  final NanoNodeType type;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(type.iconData, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            type.displayName,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
