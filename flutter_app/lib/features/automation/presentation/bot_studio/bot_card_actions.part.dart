// bot_card_actions.part.dart — Pie de acciones Material 3 (telemetría, Probar y menú contextual).
part of 'bot_card.dart';

extension _BotCardActions on BotCard {
  Widget _buildFooter(ColorScheme scheme) => Row(
    children: [
      ValueListenableBuilder<int>(
        valueListenable: BotExecutionHistoryStore.revision,
        builder: (_, _, _) {
          final st = BotExecutionHistoryStore.statsForBot(bot.id);
          if (st.total == 0) return const SizedBox.shrink();
          final pct = ((st.okCount * 100) / st.total).round();
          return Text(
            '${st.total} ejec. · $pct% OK',
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          );
        },
      ),
      const Spacer(),
      if (onTest != null)
        FilledButton.tonalIcon(
          onPressed: onTest,
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          icon: const Icon(NanoIcons.play, size: 14),
          label: const Text('Probar', style: TextStyle(fontSize: 11.5)),
        ),
      const SizedBox(width: 2),
      PopupMenuButton<String>(
        tooltip: 'Opciones del bot',
        icon: Icon(NanoIcons.more, size: 19, color: scheme.onSurfaceVariant),
        onSelected: (v) {
          if (v == 'edit') onEdit();
          if (v == 'delete') onDelete?.call();
        },
        itemBuilder: (_) => [
          const PopupMenuItem(
            value: 'edit',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(NanoIcons.filter, size: 17),
              title: Text('Configurar'),
            ),
          ),
          if (onDelete != null && bot.role != BotRole.personal)
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(NanoIcons.delete, size: 17, color: scheme.error),
                title: Text('Eliminar bot', style: TextStyle(color: scheme.error)),
              ),
            ),
        ],
      ),
    ],
  );
}
