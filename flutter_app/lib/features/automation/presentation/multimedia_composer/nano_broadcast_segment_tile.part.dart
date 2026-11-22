part of 'nano_broadcast_lists_sheet.dart';

/// QUÉ HACE: Tarjeta espaciosa de un grupo de difusión con acciones claras y arrastre.
class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    required this.index,
    required this.list,
    required this.hasCurrentSelection,
    required this.onReplace,
    required this.onMerge,
    required this.onEditMembers,
    required this.onUpdateWithCurrent,
    required this.onRename,
    required this.onDelete,
  });

  final int index;
  final BroadcastContactList list;
  final bool hasCurrentSelection;
  final VoidCallback onReplace;
  final VoidCallback onMerge;
  final VoidCallback onEditMembers;
  final VoidCallback onUpdateWithCurrent;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = list.recipients.take(4).join(', ');
    final suffix = list.recipients.length > 4 ? '…' : '';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    '${list.recipients.length}',
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onReplace,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          list.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preview.isEmpty ? 'Sin contactos aún' : '$preview$suffix',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.drag_handle_rounded, size: 20),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'use') onReplace();
                    if (action == 'edit') onEditMembers();
                    if (action == 'update') onUpdateWithCurrent();
                    if (action == 'rename') onRename();
                    if (action == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'use', child: Text('Usar este grupo')),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Agregar, quitar o mover'),
                    ),
                    if (hasCurrentSelection)
                      const PopupMenuItem(
                        value: 'update',
                        child: Text('Reemplazar con selección actual'),
                      ),
                    const PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                    const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.send_outlined, size: 15),
                  label: const Text('Usar grupo'),
                  onPressed: onReplace,
                ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Editar'),
                  onPressed: onEditMembers,
                ),
                if (hasCurrentSelection)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.playlist_add_rounded, size: 15),
                    label: const Text('Combinar'),
                    onPressed: onMerge,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _renameBroadcastList(
  BuildContext context,
  WidgetRef ref,
  BroadcastContactList list,
) async {
  final newName = await showBroadcastListNameDialog(
    context,
    initialName: list.name,
    title: 'Renombrar segmento',
    confirmLabel: 'Renombrar',
  );
  if (newName == null) return;
  await ref.read(broadcastContactListsProvider.notifier).renameList(list.id, newName);
}

Future<void> _confirmDeleteBroadcastList(
  BuildContext context,
  WidgetRef ref,
  BroadcastContactList list,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eliminar lista'),
      content: Text('¿Seguro que deseas eliminar el grupo "${list.name}"?'),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Eliminar')),
      ],
    ),
  );
  if (confirmed != true) return;
  HapticFeedback.lightImpact();
  await ref.read(broadcastContactListsProvider.notifier).deleteList(list.id);
}
