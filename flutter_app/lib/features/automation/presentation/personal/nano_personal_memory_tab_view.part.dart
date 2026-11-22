part of 'nano_personal_memory_tab.dart';

/// Vista separada del ciclo de vida y persistencia del perfil.
extension _NanoPersonalMemoryTabView on _NanoPersonalMemoryTabState {
  /// Presenta datos existentes con margen comun; el estado conserva carga y escritura.
  Widget _buildView(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final visual = AutomationVisual.of(context);

    return ListView(
      padding: nanoPersonalTabPadding(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (_writing) const LinearProgressIndicator(),
        if (_error != null)
          TextButton(
            onPressed: _loadMemories,
            child: Text('$_error Reintentar'),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(CupertinoIcons.sparkles, size: 18, color: visual.text),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Datos reales sobre ti para responder con la verdad y nunca inventar hechos.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: visual.textMuted),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: NanoGlassButton(
            onPressed: _writing ? null : () => _addOrEditMemory(),
            icon: CupertinoIcons.add,
            label: 'Agregar nuevo dato sobre mí',
          ),
        ),
        const SizedBox(height: 12),
        if (_memories.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Sin datos registrados todavía.\nAgrega información que Nano deba recordar sobre ti.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: visual.textMuted),
              ),
            ),
          )
        else
          for (var i = 0; i < _memories.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _buildMemoryRow(context, visual, _memories[i]),
          ],
      ],
    );
  }

  /// Reserva la esquina para las acciones y da todo el ancho al dato guardado.
  Widget _buildMemoryRow(
    BuildContext context,
    AutomationVisualPalette visual,
    PersonalMemory m,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      key: ValueKey(m.id),
      padding: const EdgeInsets.only(bottom: 10),
      child: NanoCornerMenuContent(
        title: Text(
          m.key,
          style: textTheme.labelMedium?.copyWith(
            fontFamily: 'Inter',
            color: visual.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        menu: NanoCornerMenu<_MemoryAction>(
          tooltip: 'Acciones de ${m.key}',
          enabled: !_writing,
          onSelected: (action) {
            switch (action) {
              case _MemoryAction.edit:
                _addOrEditMemory(m);
              case _MemoryAction.delete:
                _deleteMemory(m);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: _MemoryAction.edit, child: Text('Editar')),
            PopupMenuItem(value: _MemoryAction.delete, child: Text('Eliminar')),
          ],
        ),
        body: Text(
          m.value,
          style: textTheme.bodyMedium?.copyWith(color: visual.text),
        ),
      ),
    );
  }
}

enum _MemoryAction { edit, delete }
