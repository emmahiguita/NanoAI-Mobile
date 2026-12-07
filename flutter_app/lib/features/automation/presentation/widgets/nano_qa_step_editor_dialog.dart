// nano_qa_step_editor_dialog.dart — Pantalla completa para editar pasos QA sin overflows.
//
// QUÉ HACE:
// Permite añadir, editar, reordenar y eliminar pasos [NanoQaStep] (`tapText`, `tapById`,
// `typeText`, `swipe`, `waitForVisible`, `openApp`, `back`, `snapshot`, etc.) a pantalla
// completa dentro del módulo Estudio QA sin editar JSON manualmente.
//
// CÓMO FUNCIONA:
// Se abre con [MaterialPageRoute] (`Scaffold` + `SafeArea` + `AppBar`), ubicando
// `Guardar (N)` en la barra superior, `+ Añadir paso` como botón flotante y controles
// compactos (`↑`, `↓`, `🗑`) por fila para aprovechar 100% del ancho disponible.
//
// POR QUÉ EXISTE:
// Elimina el overflow de 11 px y los cortes de texto del modal anterior (< 195 líneas, SRP).
library;

import 'package:flutter/material.dart';

import '../../engine/testing/nano_qa_step_runner.dart';
import 'nano_qa_step_form_dialog.dart';

/// Abre el editor visual de pasos QA a pantalla completa y devuelve la lista o `null`.
Future<List<NanoQaStep>?> showNanoQaStepEditor(
  BuildContext context, {
  required String suiteName,
  required List<NanoQaStep> initialSteps,
}) => Navigator.of(context, rootNavigator: true).push<List<NanoQaStep>>(
  MaterialPageRoute<List<NanoQaStep>>(
    builder: (_) => _QaStepEditorScreen(suiteName: suiteName, initialSteps: initialSteps),
  ),
);

class _QaStepEditorScreen extends StatefulWidget {
  const _QaStepEditorScreen({required this.suiteName, required this.initialSteps});

  final String suiteName;
  final List<NanoQaStep> initialSteps;

  @override
  State<_QaStepEditorScreen> createState() => _QaStepEditorScreenState();
}

class _QaStepEditorScreenState extends State<_QaStepEditorScreen> {
  late final List<NanoQaStep> _steps = List<NanoQaStep>.from(widget.initialSteps);

  Future<void> _addOrEdit({int? index}) async {
    final current = index != null ? _steps[index] : const NanoQaStep(action: NanoQaAction.tapText);
    final edited = await showNanoQaStepFormDialog(context, current);
    if (edited == null || !mounted) return;
    setState(() {
      if (index == null) {
        _steps.add(edited);
      } else {
        _steps[index] = edited;
      }
    });
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _steps.length) return;
    setState(() {
      final item = _steps.removeAt(index);
      _steps.insert(target, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Editar pasos', style: TextStyle(fontSize: 17)),
            Text(
              widget.suiteName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _steps.isEmpty ? null : () => Navigator.of(context).pop(_steps),
              icon: const Icon(Icons.check_rounded, size: 17),
              label: Text('Guardar (${_steps.length})'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Añadir paso'),
      ),
      body: SafeArea(
        child: _steps.isEmpty
            ? const Center(child: Text('Sin pasos. Toca "Añadir paso" para empezar.'))
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                itemCount: _steps.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final s = _steps[i];
                  final detail = [
                    if (s.target.isNotEmpty) s.target,
                    if (s.value.isNotEmpty) 'val="${s.value}"',
                  ].join(' · ');
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    onTap: () => _addOrEdit(index: i),
                    title: Text(
                      '${i + 1}. ${s.action.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      detail.isEmpty ? '${s.timeoutMs} ms' : detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          tooltip: 'Subir',
                          icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                          onPressed: i > 0 ? () => _move(i, -1) : null,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          tooltip: 'Bajar',
                          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                          onPressed: i < _steps.length - 1 ? () => _move(i, 1) : null,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          tooltip: 'Eliminar',
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          onPressed: () => setState(() => _steps.removeAt(i)),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
