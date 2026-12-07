part of 'nano_qa_report_sheet.dart';

// nano_qa_report_header.part.dart — AppBar y tarjeta de control del Estudio QA.
//
// QUÉ HACE:
// Provee la barra superior (`AppBar`) con píldora de estado (`LISTO` / `APROBADO` /
// `CON FALLOS`) y menú de exportación (`PDF / JSON / Script / Markdown`), más una
// tarjeta ejecutiva compacta con acciones adaptativas sin overflow (`Escanear`,
// `Ejecutar`, `Editar`, `Importar`).
//
// CÓMO FUNCIONA:
// Usa [Wrap] con densidad compacta para que los botones nunca desborden en pantallas
// estrechas ni con escalas de texto grandes.
//
// POR QUÉ EXISTE:
// Separa la presentación de controles de suite del estado principal (< 165 líneas, SRP).

class _QaSuiteControlCard extends StatelessWidget {
  const _QaSuiteControlCard({
    required this.suiteName,
    required this.isPreview,
    required this.passedCount,
    required this.totalCount,
    required this.totalMs,
    required this.busy,
    required this.statusMsg,
    required this.needsAccessibility,
    required this.needsOverlay,
    required this.isRecording,
    required this.onScanApp,
    required this.onRecordFlow,
    required this.onStopRecording,
    required this.onRunScript,
    required this.onStopRun,
    required this.onEditSteps,
    required this.onImportJson,
    required this.onOpenAccessibility,
    required this.onOpenOverlay,
  });

  final String suiteName;
  final bool isPreview;
  final int passedCount;
  final int totalCount;
  final int totalMs;
  final bool busy;
  final String? statusMsg;
  final bool needsAccessibility;
  final bool needsOverlay;
  final bool isRecording;
  final VoidCallback onScanApp;
  final VoidCallback onRecordFlow;
  final VoidCallback onStopRecording;
  final VoidCallback onRunScript;
  final VoidCallback onStopRun;
  final VoidCallback onEditSteps;
  final VoidCallback onImportJson;
  final VoidCallback onOpenAccessibility;
  final VoidCallback onOpenOverlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            suiteName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            totalCount == 0
                ? 'Escanea cualquier app instalada o elige un script guardado.'
                : '${isPreview ? "$totalCount pasos listos" : "$passedCount/$totalCount pasos"} · $totalMs ms',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: busy ? null : onScanApp,
                icon: const Icon(Icons.account_tree_rounded, size: 17),
                label: const Text('Escanear'),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: busy ? null : onRunScript,
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Ejecutar'),
              ),
              if (isRecording)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: busy ? null : onStopRecording,
                  icon: const Icon(Icons.stop_circle_outlined, size: 17),
                  label: const Text('Detener'),
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: busy ? null : onRecordFlow,
                  icon: Icon(Icons.fiber_manual_record_rounded, size: 14, color: colors.error),
                  label: const Text('Grabar'),
                ),
              if (busy)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.errorContainer,
                    foregroundColor: colors.onErrorContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onStopRun,
                  icon: const Icon(Icons.stop_rounded, size: 17),
                  label: const Text('Detener'),
                ),
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                tooltip: 'Editar pasos',
                onPressed: busy ? null : onEditSteps,
                icon: const Icon(Icons.edit_note_rounded, size: 19),
              ),
              IconButton.outlined(
                visualDensity: VisualDensity.compact,
                tooltip: 'Importar JSON',
                onPressed: busy ? null : onImportJson,
                icon: const Icon(Icons.upload_file_rounded, size: 19),
              ),
            ],
          ),
          if (statusMsg != null) ...[
            const SizedBox(height: 8),
            Text(
              statusMsg!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          if (needsAccessibility || needsOverlay) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (needsAccessibility)
                  FilledButton.tonalIcon(
                    onPressed: busy ? null : onOpenAccessibility,
                    icon: const Icon(Icons.accessibility_new_rounded, size: 17),
                    label: const Text('Activar Accesibilidad'),
                  ),
                if (needsOverlay)
                  OutlinedButton.icon(
                    onPressed: busy ? null : onOpenOverlay,
                    icon: const Icon(Icons.layers_outlined, size: 17),
                    label: const Text('Activar HUD flotante'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
