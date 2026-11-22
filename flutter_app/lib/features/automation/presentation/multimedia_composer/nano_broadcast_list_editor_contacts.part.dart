part of 'nano_broadcast_list_editor_sheet.dart';

/// Vista de selección con chips removibles, búsqueda, selector nativo y etiqueta de verificación.
class _BroadcastEditorChooseView extends StatelessWidget {
  const _BroadcastEditorChooseView({
    required this.contactsAsync,
    required this.filtered,
    required this.selected,
    required this.searchController,
    required this.query,
    required this.hasPermission,
    required this.onRequestPermission,
    required this.onPickSingleContact,
    required this.onQueryChanged,
    required this.onClearQuery,
    required this.onToggle,
  });

  final AsyncValue<List<WhatsAppContact>> contactsAsync;
  final List<WhatsAppContact> filtered;
  final List<String> selected;
  final TextEditingController searchController;
  final String query;
  final bool hasPermission;
  final VoidCallback onRequestPermission;
  final VoidCallback onPickSingleContact;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canAddManual = query.trim().length >= 2 && !selected.contains(query.trim());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected.isNotEmpty) ...[
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: selected.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final name = selected[i];
                return InputChip(
                  label: Text(name, style: theme.textTheme.labelSmall),
                  visualDensity: VisualDensity.compact,
                  onDeleted: () => onToggle(name),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                onChanged: onQueryChanged,
                decoration: InputDecoration(
                  hintText: 'Buscar o escribir nombre / teléfono...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: onClearQuery,
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Elegir contacto de la agenda del sistema',
              onPressed: onPickSingleContact,
              icon: const Icon(CupertinoIcons.person_badge_plus, size: 18),
            ),
          ],
        ),
        if (canAddManual) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              label: Text('Agregar "${query.trim()}" al grupo'),
              onPressed: () {
                onToggle(query.trim());
                onClearQuery();
              },
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: !hasPermission
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Permiso de agenda desactivado.',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Autoriza el acceso para listar todos tus contactos o elige uno puntual.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: onPickSingleContact,
                            icon: const Icon(CupertinoIcons.person_badge_plus, size: 15),
                            label: const Text('Elegir uno'),
                          ),
                          FilledButton(
                            onPressed: onRequestPermission,
                            child: const Text('Permitir agenda'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : contactsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, __) => const Center(
                    child: Text('No se pudieron cargar los contactos.'),
                  ),
                  data: (_) => filtered.isEmpty
                      ? const Center(child: Text('No hay contactos que coincidan.'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final c = filtered[i];
                            final sub = c.number.isEmpty
                                ? c.detectionLabel
                                : '${c.number} · ${c.detectionLabel}';
                            return CheckboxListTile(
                              dense: true,
                              value: selected.contains(c.name),
                              title: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onChanged: (_) => onToggle(c.name),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }
}
