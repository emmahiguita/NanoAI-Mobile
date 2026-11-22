import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Modelo de aviso accionable para [NanoNotificationStack].
@immutable
class NanoNoticeItem {
  const NanoNoticeItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.isWarning = false,
    this.actionLabel,
    this.onAction,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isWarning;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Tarjeta individual usada dentro de [NanoNotificationStack].
class NanoNoticeCard extends StatelessWidget {
  const NanoNoticeCard({
    super.key,
    required this.item,
    required this.colors,
    this.badgeText,
  });

  final NanoNoticeItem item;
  final NanoColors colors;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final accent = item.isWarning ? colors.error : colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 0.85,
        ),
      ),
      child: Row(
        children: [
          Icon(item.icon, size: 20, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (badgeText != null) ...[
            const SizedBox(width: 8),
            Text(
              badgeText!,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ] else if (item.actionLabel != null && item.onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: item.onAction,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(item.actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
