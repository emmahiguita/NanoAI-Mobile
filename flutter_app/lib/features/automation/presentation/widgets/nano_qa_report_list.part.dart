part of 'nano_qa_report_sheet.dart';

// nano_qa_report_list.part.dart — Lista visual e inspector por paso de Estudio QA.
//
// QUÉ HACE:
// Renderiza cada paso ejecutado o importado con estado PASS/FAIL, acción, detalle y latencia,
// permitiendo tocar cualquier fila para inspeccionar parámetros completos y evidencia PNG.
//
// CÓMO FUNCIONA:
// Evita I/O síncrono (`existsSync`) dentro de `itemBuilder` para no bloquear el Main Thread;
// carga imágenes de evidencia de forma segura con `errorBuilder` dentro de `showNanoGlassWindow`.
//
// POR QUÉ EXISTE:
// Da observabilidad estilo n8n Executions sin jank en scroll (< 120 líneas, SRP).
class _QaReportResultsList extends StatelessWidget {
  const _QaReportResultsList({
    required this.results,
    required this.activeSuiteName,
    required this.busy,
    required this.onSelectBuiltin,
  });

  final List<NanoQaStepResult> results;
  final String activeSuiteName;
  final bool busy;
  final ValueChanged<NanoQaSavedSuite> onSelectBuiltin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final builtins = NanoQaBuiltinSuites.all;
    final quickStrip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          for (final suite in builtins)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(suite.suiteName.replaceFirst('QA · ', '')),
                selected: activeSuiteName == suite.suiteName,
                visualDensity: VisualDensity.compact,
                onSelected: busy ? null : (_) => onSelectBuiltin(suite),
              ),
            ),
        ],
      ),
    );
    if (results.isEmpty) {
      return Column(
        children: [
          quickStrip,
          Expanded(
            child: Center(
              child: Text(
                'Elige una prueba integrada arriba o usa "Escanear", "Grabar" o "Importar JSON".',
                style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        quickStrip,
        Expanded(
          child: ListView.separated(
            itemCount: results.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (itemCtx, i) {
              final r = results[i];
              final hasPhoto = (r.evidencePath ?? '').isNotEmpty;
              return ListTile(
                dense: true,
                leading: Icon(
                  r.passed ? Icons.check_circle_rounded : Icons.error_rounded,
                  color: r.passed ? colors.primary : colors.error,
                  size: 20,
                ),
                title: Text('${r.index}. ${r.step.action.name}'),
                subtitle: Text(r.detail, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasPhoto)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Icons.image_outlined, size: 16, color: colors.primary),
                      ),
                    Text('${r.elapsedMs} ms', style: theme.textTheme.labelSmall),
                  ],
                ),
                onTap: () => _showStepInspector(itemCtx, r),
              );
            },
          ),
        ),
      ],
    );
  }

  void _showStepInspector(BuildContext context, NanoQaStepResult r) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    showNanoGlassWindow<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Paso ${r.index} · ${r.step.action.name} (${r.passed ? "PASS" : "FAIL"} · ${r.elapsedMs} ms)',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (r.step.target.isNotEmpty) Text('Objetivo: ${r.step.target}', style: theme.textTheme.bodySmall),
              if (r.step.value.isNotEmpty) Text('Valor: ${r.step.value}', style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              SelectableText(
                r.detail.isEmpty ? 'Sin detalle adicional.' : r.detail,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              if ((r.evidencePath ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(r.evidencePath!),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Text(
                      'Evidencia PNG no disponible en disco.',
                      style: theme.textTheme.labelSmall?.copyWith(color: colors.error),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
