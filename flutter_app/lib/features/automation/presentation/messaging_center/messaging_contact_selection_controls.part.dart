part of 'messaging_contact_selection_list.dart';

/// Controles de selección masiva rápidos, sin desbordamientos y con acciones directas
/// para seleccionar todos, deseleccionar, activar/pausar IA y asignar agente.
extension _MessagingContactSelectionControls
    on _MessagingContactSelectionListState {
  /// En modo normal expone acceso directo a «Seleccionar todos» y «Seleccionar»;
  /// en modo activo permite seleccionar todos, deseleccionar, pausar/activar y asignar.
  Widget _buildSelectionControls() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    if (!_selecting) return _buildCollapsedToolbar(colors);

    final targets = _targets;
    final hasAny = targets.isNotEmpty;
    final all =
        widget.contacts.isNotEmpty && targets.length == widget.contacts.length;
    final disabled = !hasAny || _saving;
    final btnStyle = OutlinedButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      foregroundColor: colors.onSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
    final linkStyle = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.32 : 0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${targets.length} de ${widget.contacts.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (!all)
                TextButton(
                  style: linkStyle,
                  onPressed: _saving ? null : _selectAllVisible,
                  child: const Text('Todos', style: TextStyle(fontSize: 11.5)),
                ),
              if (hasAny) ...[
                const SizedBox(width: 4),
                TextButton(
                  style: linkStyle,
                  onPressed: _saving ? null : _clearSelection,
                  child: const Text('Deseleccionar', style: TextStyle(fontSize: 11.5)),
                ),
              ],
              const SizedBox(width: 4),
              TextButton(
                style: linkStyle,
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _selecting = false;
                        _selected.clear();
                      }),
                child: Text(
                  'Cerrar',
                  style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: btnStyle,
                  onPressed: disabled ? null : () => _setSelectedAi(false),
                  child: const Text('Pausar selección', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: btnStyle,
                  onPressed: disabled ? null : () => _setSelectedAi(true),
                  child: const Text('Activar selección', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ConversationAgentId>(
                  initialValue: _agent,
                  isExpanded: true,
                  isDense: true,
                  decoration: InputDecoration(
                    labelText: 'Agente',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: [
                    for (final a in ConversationAgentId.values)
                      DropdownMenuItem(value: a, child: Text(a.displayName, style: const TextStyle(fontSize: 12))),
                  ],
                  onChanged: _saving ? null : (a) => setState(() => _agent = a ?? _agent),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: disabled ? null : _assignAgent,
                child: const Text('Asignar', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          if (_saving) ...[const SizedBox(height: 8), const LinearProgressIndicator()],
        ],
      ),
    );
  }

  Widget _buildCollapsedToolbar(ColorScheme colors) {
    final linkStyle = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.25))),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Lista (${widget.contacts.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              style: linkStyle,
              onPressed: () {
                setState(() => _selecting = true);
                _selectAllVisible();
              },
              child: const Text('Seleccionar todos', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 4),
            TextButton(
              style: linkStyle,
              onPressed: () => setState(() {
                _selecting = true;
                _selected.clear();
              }),
              child: const Text('Seleccionar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}
