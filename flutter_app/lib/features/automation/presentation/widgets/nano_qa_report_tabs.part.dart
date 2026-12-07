part of 'nano_qa_report_sheet.dart';

// nano_qa_report_tabs.part.dart — Pestaña de biblioteca de Scripts QA.
//
// QUÉ HACE:
// Renderiza la vista `Scripts` (biblioteca persistente de scripts creados/escaneados/grabados
// listos para seleccionar, editar, renombrar, duplicar, eliminar o ejecutar con 1 toque).
//
// CÓMO FUNCIONA:
// Consume `List<NanoQaSavedSuite>` usando tarjetas compactas compatibles con Nano Glass y
// Material 3 Expressive, delegando acciones al estado padre.
//
// POR QUÉ EXISTE:
// Mantiene cada pestaña del Estudio QA por debajo de 150 líneas (SRP).

class _QaSavedScriptsList extends StatelessWidget {
  const _QaSavedScriptsList({
    required this.suites,
    required this.activeSuiteName,
    required this.busy,
    required this.onCreateNew,
    required this.onSelect,
    required this.onRun,
    required this.onEdit,
    required this.onRename,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<NanoQaSavedSuite> suites;
  final String activeSuiteName;
  final bool busy;
  final VoidCallback onCreateNew;
  final ValueChanged<NanoQaSavedSuite> onSelect;
  final ValueChanged<NanoQaSavedSuite> onRun;
  final ValueChanged<NanoQaSavedSuite> onEdit;
  final ValueChanged<NanoQaSavedSuite> onRename;
  final ValueChanged<NanoQaSavedSuite> onDuplicate;
  final ValueChanged<NanoQaSavedSuite> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: busy ? null : onCreateNew,
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Nuevo script'),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: suites.isEmpty
              ? Center(
                  child: Text(
                    'Aún no hay scripts guardados.\nUsa "Escanear", "Grabar" o "Nuevo script".',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                  ),
                )
              : ListView.separated(
                  itemCount: suites.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final s = suites[i];
                    final isActive = s.suiteName == activeSuiteName;
                    return Material(
                      color: isActive
                          ? colors.primaryContainer.withValues(alpha: 0.28)
                          : colors.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: busy ? null : () => onSelect(s),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.integration_instructions_rounded,
                                size: 20,
                                color: isActive ? colors.primary : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.suiteName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${s.steps.length} pasos · ${_formatShortIso(s.updatedAtIso)}',
                                      style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Ejecutar script',
                                icon: Icon(Icons.play_arrow_rounded, color: colors.primary),
                                onPressed: busy ? null : () => onRun(s),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Gestionar script',
                                enabled: !busy,
                                icon: const Icon(Icons.more_vert_rounded, size: 19),
                                onSelected: (action) {
                                  if (action == 'edit') onEdit(s);
                                  if (action == 'rename') onRename(s);
                                  if (action == 'dup') onDuplicate(s);
                                  if (action == 'del') onDelete(s);
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Editar pasos')),
                                  PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                                  PopupMenuItem(value: 'dup', child: Text('Duplicar')),
                                  PopupMenuItem(value: 'del', child: Text('Eliminar')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
