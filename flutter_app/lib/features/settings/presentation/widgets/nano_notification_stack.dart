import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'nano_notice_card.dart';

export 'nano_notice_card.dart' show NanoNoticeItem;

/// Pila interactiva de avisos inspirada en Kokonut UI Notification Stack.
///
/// En estado colapsado apila las tarjetas con profundidad y desplazamiento; al
/// tocar se despliega con curva expresiva y permite deslizar para descartar.
class NanoNotificationStack extends StatefulWidget {
  const NanoNotificationStack({
    super.key,
    required this.items,
    required this.onDismiss,
  });

  final List<NanoNoticeItem> items;
  final ValueChanged<String> onDismiss;

  @override
  State<NanoNotificationStack> createState() => _NanoNotificationStackState();
}

class _NanoNotificationStackState extends State<NanoNotificationStack> {
  bool _expanded = false;

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final colors = NanoThemeExtension.of(context).colors;
    final reduceMotion = NanoMotion.reduceMotion(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 340);

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _expanded || items.length == 1
          ? _buildExpanded(context, colors, items)
          : _buildCollapsedDeck(context, colors, items, duration),
    );
  }

  Widget _buildCollapsedDeck(
    BuildContext context,
    NanoColors colors,
    List<NanoNoticeItem> items,
    Duration duration,
  ) {
    final visible = items.take(3).toList();
    final extraHeight = (visible.length - 1) * 10.0;
    return GestureDetector(
      onTap: _toggle,
      child: SizedBox(
        height: 82 + extraHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = visible.length - 1; i >= 0; i--)
              AnimatedPositioned(
                duration: duration,
                curve: Curves.easeOutBack,
                top: i * 9.0,
                left: i * 6.0,
                right: i * 6.0,
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: (1.0 - i * 0.16).clamp(0.55, 1.0),
                  child: NanoNoticeCard(
                    item: visible[i],
                    colors: colors,
                    badgeText:
                        i == 0 && items.length > 1 ? '+${items.length - 1}' : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpanded(
    BuildContext context,
    NanoColors colors,
    List<NanoNoticeItem> items,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Text(
                  'Avisos (${items.length})',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _toggle,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('Contraer'),
                ),
              ],
            ),
          ),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Dismissible(
            key: ValueKey('notice-${items[i].id}'),
            direction: DismissDirection.horizontal,
            onDismissed: (_) => widget.onDismiss(items[i].id),
            child: NanoNoticeCard(item: items[i], colors: colors),
          ),
        ],
      ],
    );
  }
}
