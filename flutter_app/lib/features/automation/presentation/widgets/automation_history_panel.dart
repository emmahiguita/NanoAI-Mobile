import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../engine/testing/nano_qa_step_runner.dart';
import '../../ledger/automation_activity_event.dart';
import '../../ledger/automation_activity_store.dart';
import 'automation_history_run_tile.dart';
import 'nano_qa_report_sheet.dart';

/// Ventana de lectura sobre el registro SQLite existente. No reproduce acciones.
Future<void> showAutomationHistory(BuildContext context) =>
    showNanoGlassWindow<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
      builder: (_) => const AutomationHistoryPanel(),
    );

/// Consulta la bitácora y muestra sus ejecuciones en una ventana desplazable.
class AutomationHistoryPanel extends StatefulWidget {
  const AutomationHistoryPanel({super.key});

  /// Crea el estado que observa las revisiones de la bitácora.
  @override
  State<AutomationHistoryPanel> createState() => _AutomationHistoryPanelState();
}

/// Mantiene la lectura actual y la actualiza al cambiar la bitácora.
class _AutomationHistoryPanelState extends State<AutomationHistoryPanel> {
  final _store = AutomationActivityStore.instance;
  late Future<List<AutomationActivityEvent>> _load;

  /// Inicia la lectura y se suscribe a los cambios del registro.
  @override
  void initState() {
    super.initState();
    _load = _store.read();
    _store.revision.addListener(_refresh);
  }

  /// Solicita una nueva instantánea sin descartar la vista anterior al cargar.
  void _refresh() {
    if (mounted) setState(() => _load = _store.read());
  }

  /// Retira el listener al cerrar la ventana.
  @override
  void dispose() {
    _store.revision.removeListener(_refresh);
    super.dispose();
  }

  /// Desplaza encabezado, avisos y ejecuciones juntos para usar toda la altura disponible.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<AutomationActivityEvent>>(
      future: _load,
      builder: (context, snapshot) {
        final groups = <String, List<AutomationActivityEvent>>{};
        for (final event
            in snapshot.data ?? const <AutomationActivityEvent>[]) {
          (groups[event.runId] ??= []).add(event);
        }
        final runs = groups.values.toList(growable: false);
        return CustomScrollView(
          shrinkWrap: true,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Historial de acciones',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _openQaReport(context, runs),
                        icon: const Icon(Icons.assignment_outlined, size: 18),
                        label: const Text('Informe QA'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Despliega una ejecución para consultar sus llamadas y resultados.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (snapshot.hasError) ...[
                    const SizedBox(height: 12),
                    const Text('No se pudo consultar el historial.'),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _refresh,
                        child: const Text('Volver a consultar'),
                      ),
                    ),
                  ] else if (!snapshot.hasData)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    if (!_store.persisted)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'El almacenamiento local no está disponible. Se muestran los registros disponibles en esta sesión.',
                        ),
                      ),
                    if (runs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 16),
                        child: Text('Todavía no hay acciones registradas.'),
                      ),
                  ],
                ],
              ),
            ),
            SliverList.builder(
              itemCount: runs.length,
              findChildIndexCallback: (key) {
                final index = runs.indexWhere(
                  (run) => PageStorageKey(run.first.runId) == key,
                );
                return index < 0 ? null : index;
              },
              itemBuilder: (context, index) {
                final run = runs[index];
                return AutomationHistoryRunTile(
                  key: PageStorageKey(run.first.runId),
                  events: run.reversed.toList(growable: false),
                );
              },
            ),
          ],
        );
      },
    );
  }

  /// Convierte la ejecución más reciente en informe QA auditable o abre visor vacío para importar.
  void _openQaReport(
    BuildContext context,
    List<List<AutomationActivityEvent>> runs,
  ) {
    final latest = runs.isEmpty ? const <AutomationActivityEvent>[] : runs.first;
    final results = [
      for (var i = 0; i < latest.length; i++)
        NanoQaStepResult(
          index: i + 1,
          step: NanoQaStep(
            action: NanoQaAction.snapshot,
            target: latest[i].target.isNotEmpty ? latest[i].target : latest[i].route,
          ),
          passed: latest[i].state != 'failed' && latest[i].state != 'error',
          elapsedMs: 0,
          detail: latest[i].detail.isNotEmpty ? latest[i].detail : '${latest[i].route} (${latest[i].state})',
        ),
    ];
    final allPassed = results.every((r) => r.passed);
    NanoQaReportSheet.show(
      context,
      suiteName: latest.isEmpty ? 'Auditoría Nano' : 'Última ejecución',
      allPassed: allPassed,
      results: results,
    );
  }
}
