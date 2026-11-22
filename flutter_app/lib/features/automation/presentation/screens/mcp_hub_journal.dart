part of 'mcp_skills_hub_screen.dart';

/// Presentación MCP: journal; no ejecuta herramientas.
extension _McpHubJournal on _McpSkillsHubScreenState {
  /// Filtra la instantánea sin recortar etiquetas; no inicia una suscripción.
  Widget _buildTelemetryTab(AutomationVisualPalette visual) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final filtered = _journalEntries.where((e) {
      if (_logFilter == 'mcp') return e.actionSignature.contains('mcp');
      if (_logFilter == 'skills') return e.semanticAction.isNotEmpty;
      if (_logFilter == 'failed') {
        return e.status == ExecutionJournalStatus.failed ||
            e.status == ExecutionJournalStatus.cancelled;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 2 : 6),
          child: Text(
            _journalCapturedAt == null
                ? "Registro aún no consultado"
                : "Consulta manual · ${_journalCapturedAt!.toLocal().toString().substring(0, 16)}",
            style: TextStyle(color: visual.textMuted, fontSize: 11),
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 2 : 6),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final f in [
                      ('all', 'Todos'),
                      ('mcp', 'MCP'),
                      ('skills', 'Skills'),
                      ('failed', 'Fallos'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          side: _logFilter == f.$1
                              ? BorderSide(
                                  color: visual.accent.withValues(alpha: 0.45),
                                  width: 0.8,
                                )
                              : BorderSide.none,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          selected: _logFilter == f.$1,
                          label: Text(
                            f.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _logFilter == f.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: _logFilter == f.$1
                                  ? visual.resolvedColors.onPrimaryContainer
                                  : visual.textMuted,
                            ),
                          ),
                          selectedColor: visual.resolvedColors.primaryContainer,
                          onSelected: (_) => _update(() => _logFilter = f.$1),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: _refreshingLogs
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                color: visual.textMuted,
                onPressed: _refreshingLogs ? null : _loadJournal,
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No hay registros de telemetría disponibles.',
                    style: TextStyle(color: visual.textMuted, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    isLandscape
                        ? kNanoBarScrollReserveLandscape
                        : kNanoBarScrollReserve,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) => McpTelemetryLogCard(
                    entry: filtered[index],
                    visual: visual,
                  ),
                ),
        ),
      ],
    );
  }
}
