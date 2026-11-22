part of 'nano_broadcast_list_editor_sheet.dart';

/// Lista reordenable interactivamente para mover miembros o pasarlos a otro grupo.
class _BroadcastReorderMembersList extends StatelessWidget {
  const _BroadcastReorderMembersList({
    required this.selected,
    required this.otherLists,
    required this.onReorder,
    required this.onRemove,
    required this.onMoveToList,
  });

  final List<String> selected;
  final List<BroadcastContactList> otherLists;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<String> onRemove;
  final void Function(String contact, BroadcastContactList target) onMoveToList;

  @override
  Widget build(BuildContext context) {
    if (selected.isEmpty) {
      return const Center(
        child: Text('Agrega contactos en "Elegir contactos" para ordenarlos.'),
      );
    }
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: selected.length,
      onReorder: onReorder,
      itemBuilder: (_, i) {
        final name = selected[i];
        return ListTile(
          key: ValueKey('member_$name'),
          dense: true,
          leading: ReorderableDragStartListener(
            index: i,
            child: const Icon(Icons.drag_handle_rounded, size: 20),
          ),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (otherLists.isNotEmpty)
                PopupMenuButton<BroadcastContactList>(
                  tooltip: 'Mover a otro grupo',
                  icon: const Icon(Icons.drive_file_move_outlined, size: 19),
                  onSelected: (target) => onMoveToList(name, target),
                  itemBuilder: (_) => [
                    for (final list in otherLists)
                      PopupMenuItem(
                        value: list,
                        child: Text('Mover a "${list.name}"'),
                      ),
                  ],
                ),
              IconButton(
                tooltip: 'Quitar del grupo',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => onRemove(name),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Encabezado, nombre del grupo y selector de modo (Elegir / Ordenar).
class _BroadcastEditorTopBar extends StatelessWidget {
  const _BroadcastEditorTopBar({
    required this.isEditing,
    required this.saving,
    required this.selectedCount,
    required this.nameController,
    required this.reorderMode,
    required this.onSave,
    required this.onModeChanged,
  });

  final bool isEditing;
  final bool saving;
  final int selectedCount;
  final TextEditingController nameController;
  final bool reorderMode;
  final VoidCallback onSave;
  final ValueChanged<bool> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isEditing ? 'Editar grupo de difusión' : 'Nueva lista de difusión',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton(
              onPressed: saving ? null : onSave,
              child: Text('Guardar ($selectedCount)'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: nameController,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 50,
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'Escribe un nombre para el grupo' : null,
          decoration: const InputDecoration(
            labelText: 'Nombre del grupo',
            hintText: 'Ej. Clientes VIP, Proveedores, Equipo...',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: [
            const ButtonSegment(value: false, label: Text('Elegir contactos')),
            ButtonSegment(value: true, label: Text('Ordenar ($selectedCount)')),
          ],
          selected: {reorderMode},
          onSelectionChanged: (v) => onModeChanged(v.first),
        ),
      ],
    );
  }
}
