part of 'nano_personal_contacts_tab.dart';

/// Vista separada del ciclo de vida y persistencia del perfil con tipografía M3.
extension _NanoPersonalContactsTabView on _NanoPersonalContactsTabState {
  /// Presenta datos existentes con margen comun; el estado conserva carga y escritura.
  Widget _buildView(BuildContext context) {
    final theme = Theme.of(context);
    final visible = _contacts
        .where(
          (p) =>
              p.facts['hiddenFromContacts'] != 'true' &&
              (_group == 'Todos' ||
                  PersonalContactPolicy.list(
                    p.facts['groups'],
                  ).contains(_group)),
        )
        .toList();
    return ListView(
      padding: nanoPersonalTabPadding(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (_busy) const LinearProgressIndicator(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            NanoGlassButton(
              onPressed: _busy ? null : () => _edit(),
              icon: CupertinoIcons.person_add,
              label: 'Agregar contactos a grupos',
            ),
            IconButton(
              tooltip: 'Actualizar contactos',
              onPressed: _busy ? null : _load,
              icon: const Icon(CupertinoIcons.refresh, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Una ficha por persona. Familia, amigos y clientes son etiquetas; una persona puede tener varias.',
          style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['Todos', ...PersonalContactPolicy.groups]
              .map(
                (group) => NanoGlassChip(
                  label: group,
                  selected: _group == group,
                  onTap: () => setState(() => _group = group),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        if (!_busy && visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Sin contactos en este grupo.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 4,
            ),
            title: Text(
              visible[i].displayName,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${PersonalContactPolicy.list(visible[i].facts['groups']).join(' · ')}\n'
              '${PersonalContactPolicy.conversations(visible[i]).isEmpty ? 'Sin vincular' : 'Vinculado'} · '
              '${visible[i].facts['autoReply'] == 'true' ? 'Automático permitido' : 'Solo supervisado'}',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
            ),
            onTap: _busy ? null : () => _edit(visible[i]),
            trailing: IconButton(
              tooltip: 'Retirar y pausar',
              onPressed: _busy ? null : () => _delete(visible[i]),
              icon: const Icon(CupertinoIcons.person_badge_minus, size: 18),
            ),
          ),
        ],
      ],
    );
  }
}
