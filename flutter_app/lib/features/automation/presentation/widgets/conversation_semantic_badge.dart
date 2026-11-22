import 'package:flutter/material.dart';

import '../../engine/language/conversation_semantic_tag.dart';

class ConversationSemanticBadge extends StatelessWidget {
  const ConversationSemanticBadge({
    super.key,
    required this.tag,
    this.compact = false,
  });

  final ConversationSemanticTag tag;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _color(tag, isDark: isDark);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 6,
        vertical: compact ? 2 : 2.5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.11 : 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.35),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(tag), size: compact ? 9 : 10, color: color),
          const SizedBox(width: 3),
          Text(
            tag.label.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: compact ? 7.5 : 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.35,
            ),
          ),
        ],
      ),
    );
  }

  static IconData _icon(ConversationSemanticTag tag) => switch (tag) {
    ConversationSemanticTag.greeting => Icons.waving_hand_outlined,
    ConversationSemanticTag.farewell => Icons.logout_rounded,
    ConversationSemanticTag.gratitude => Icons.favorite_border_rounded,
    ConversationSemanticTag.question => Icons.help_outline_rounded,
    ConversationSemanticTag.request => Icons.task_alt_rounded,
    ConversationSemanticTag.correction => Icons.edit_note_rounded,
    ConversationSemanticTag.profile => Icons.person_outline_rounded,
    ConversationSemanticTag.media => Icons.perm_media_outlined,
    ConversationSemanticTag.conversation => Icons.forum_outlined,
  };

  static Color _color(ConversationSemanticTag tag, {bool isDark = true}) {
    return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);
  }
}
