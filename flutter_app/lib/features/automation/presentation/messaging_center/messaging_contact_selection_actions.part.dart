part of 'messaging_contact_selection_list.dart';

/// Persistencia rápida en lote; conserva asignación y ownership como acciones separadas.
extension _MessagingContactSelectionActions
    on _MessagingContactSelectionListState {
  /// Asigna el agente seleccionado en bloques concurrentes para evitar esperas secuenciales.
  Future<void> _assignAgent() async {
    final targets = _targets;
    if (targets.isEmpty || _saving) return;
    setState(() => _saving = true);
    var assigned = 0;
    try {
      final store = ref.read(conversationAssignmentStoreProvider);
      const chunkSize = 24;
      for (var i = 0; i < targets.length; i += chunkSize) {
        final end = (i + chunkSize < targets.length)
            ? i + chunkSize
            : targets.length;
        final chunk = targets.sublist(i, end);
        await Future.wait([
          for (final contact in chunk)
            store
                .transfer(
                  _contactKey(contact),
                  _agent,
                  reason: 'messaging-center-selection',
                )
                .then((_) => assigned++),
        ]);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Agente ${_agent.displayName} asignado a $assigned contactos.',
          ),
        ),
      );
      setState(() {
        _selected.clear();
        _selecting = false;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Asignados $assigned de ${targets.length}; error: $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Pausa o reactiva todos los contactos seleccionados en una única transacción atómica.
  Future<void> _setSelectedAi(bool enabled) async {
    final targets = _targets;
    final total = targets.length;
    if (_saving || total == 0) return;
    setState(() => _saving = true);
    var failed = false;
    try {
      final store = ref.read(conversationOwnershipStoreProvider);
      await setContactsOwnershipBatch(
        store,
        targets,
        enabled ? ConversationOwner.bot : ConversationOwner.human,
      );
      ref.read(contactOwnershipVersionProvider.notifier).state++;
      _selected.clear();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          if (!failed) _selecting = false;
        });
        final action = enabled ? 'Activados' : 'Pausados';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failed
                  ? 'No se pudo completar el cambio en los $total contactos.'
                  : '$action $total contactos.',
            ),
          ),
        );
      }
    }
  }
}
