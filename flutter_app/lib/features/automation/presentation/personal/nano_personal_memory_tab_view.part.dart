part of 'nano_personal_memory_tab.dart';

/// Vista separada del ciclo de vida y persistencia del perfil.
extension _NanoPersonalMemoryTabView on _NanoPersonalMemoryTabState {
  /// Presenta datos existentes con margen comun; el estado conserva carga y escritura.
  Widget _buildView(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final visual = AutomationVisual.of(context);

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
        if (_writing) const LinearProgressIndicator(),
        if (_error != null)
          TextButton(
            onPressed: _loadMemories,
            child: Text('$_error Reintentar'),
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: visual.surface.withValues(alpha: 0.50),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: visual.outline.withValues(alpha: 0.20)),
          ),
          child: Row(
            children: [
              Icon(Icons.psychology_outlined, size: 20, color: visual.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Datos reales sobre ti para responder con la verdad y nunca inventar hechos.',
                  style: TextStyle(color: visual.text, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _writing ? null : () => _addOrEditMemory(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Agregar nuevo dato sobre mí'),
            style: FilledButton.styleFrom(
              backgroundColor: visual.accent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_memories.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Sin datos registrados todavía.\nAgrega información que Nano deba recordar sobre ti.',
                textAlign: TextAlign.center,
                style: TextStyle(color: visual.textMuted, fontSize: 13),
              ),
            ),
          )
        else
          ..._memories.map((m) => _buildMemoryCard(visual, m)),
      ],
    );
  }

  Widget _buildMemoryCard(AutomationVisualPalette visual, PersonalMemory m) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: visual.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: visual.outline.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.key,
                  style: TextStyle(
                    color: visual.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  m.value,
                  style: TextStyle(color: visual.text, fontSize: 13.5),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: _writing ? null : () => _addOrEditMemory(m),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            color: visual.textMuted,
            onPressed: _writing ? null : () => _deleteMemory(m),
          ),
        ],
      ),
    );
  }
}
