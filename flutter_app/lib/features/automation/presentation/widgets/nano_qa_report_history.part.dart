part of 'nano_qa_report_sheet.dart';

// nano_qa_report_history.part.dart — Pestaña de Historial de ejecuciones QA.
//
// QUÉ HACE:
// Renderiza el registro persistente de corridas QA (`APROBADO` / `CON FALLOS`) con pasos,
// duración en milisegundos, fecha compacta y botón para re-ejecutar o limpiar el historial.
//
// CÓMO FUNCIONA:
// Cruza cada [NanoQaRunRecord] con `savedSuites` para habilitar re-ejecución con 1 toque sin
// duplicar almacenamiento ni lógica de ejecución.
//
// POR QUÉ EXISTE:
// Separa la vista de Historial de la biblioteca de Scripts (`nano_qa_report_tabs.part.dart` < 150 líneas).

class _QaRunHistoryList extends StatelessWidget {
  const _QaRunHistoryList({
    required this.records,
    required this.savedSuites,
    required this.busy,
    required this.onRerun,
    required this.onClear,
  });

  final List<NanoQaRunRecord> records;
  final List<NanoQaSavedSuite> savedSuites;
  final bool busy;
  final ValueChanged<NanoQaSavedSuite> onRerun;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (records.isEmpty) {
      return Center(
        child: Text(
          'Todavía no hay ejecuciones registradas.\nToca "Ejecutar" en cualquier script para ver su historial.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      );
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: busy ? null : onClear,
            icon: const Icon(Icons.delete_sweep_outlined, size: 17),
            label: const Text('Limpiar historial'),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: records.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, i) {
              final r = records[i];
              final match = savedSuites.cast<NanoQaSavedSuite?>().firstWhere(
                (s) => s?.suiteName == r.suiteName,
                orElse: () => null,
              );
              final statusColor = r.allPassed ? const Color(0xFF4ADE80) : colors.error;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      r.allPassed ? Icons.check_circle_rounded : Icons.error_rounded,
                      size: 20,
                      color: statusColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.suiteName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${r.allPassed ? "APROBADO" : "CON FALLOS"} · ${r.passedCount}/${r.totalCount} pasos · ${r.totalMs} ms · ${_formatShortIso(r.executedAtIso)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if (match != null)
                      IconButton(
                        tooltip: 'Re-ejecutar',
                        icon: Icon(Icons.replay_rounded, size: 19, color: colors.primary),
                        onPressed: busy ? null : () => onRerun(match),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

String _formatShortIso(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return 'reciente';
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final mo = dt.month.toString().padLeft(2, '0');
  return '$h:$m · $d/$mo';
}
