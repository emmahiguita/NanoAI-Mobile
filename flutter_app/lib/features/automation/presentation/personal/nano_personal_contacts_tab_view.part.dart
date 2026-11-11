part of 'nano_personal_contacts_tab.dart';

/// Vista separada del ciclo de vida y persistencia del perfil.
extension _NanoPersonalContactsTabView on _NanoPersonalContactsTabState {
  /// Presenta datos existentes con margen comun; el estado conserva carga y escritura.
  Widget _buildView(BuildContext context) {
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
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        MediaQuery.orientationOf(context) == Orientation.landscape
            ? kNanoBarScrollReserveLandscape
            : kNanoBarScrollReserve,
      ),
      children: [
        if (_busy) const LinearProgressIndicator(),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Agregar contactos a grupos'),
            ),
            IconButton(
              tooltip: 'Actualizar contactos',
              onPressed: _busy ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const Text(
          'Una ficha por persona. Familia, amigos y clientes son etiquetas; una persona puede tener varias.',
        ),
        Wrap(
          spacing: 6,
          children: ['Todos', ...PersonalContactPolicy.groups]
              .map(
                (group) => ChoiceChip(
                  label: Text(group),
                  selected: _group == group,
                  onSelected: (_) => setState(() => _group = group),
                ),
              )
              .toList(),
        ),
        if (_error != null) Text(_error!),
        if (!_busy && visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Sin contactos en este grupo.'),
          ),
        for (final contact in visible)
          Card(
            child: ListTile(
              title: Text(contact.displayName),
              subtitle: Text(
                '${PersonalContactPolicy.list(contact.facts['groups']).join(' · ')}\n'
                '${PersonalContactPolicy.conversations(contact).isEmpty ? 'Sin vincular' : 'Vinculado'} · '
                '${contact.facts['autoReply'] == 'true' ? 'Automático permitido' : 'Solo supervisado'}',
              ),
              onTap: _busy ? null : () => _edit(contact),
              trailing: IconButton(
                tooltip: 'Retirar y pausar',
                onPressed: _busy ? null : () => _delete(contact),
                icon: const Icon(Icons.person_remove_outlined),
              ),
            ),
          ),
      ],
    );
  }
}
