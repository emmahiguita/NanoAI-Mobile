import 'package:flutter/material.dart';

import '../../engine/intelligence/scanner/document_scanner_contracts.dart';
import '../../engine/intelligence/scanner/expense_splitter_service.dart';
import 'document_studio_widgets.dart';

/// QUÉ HACE: Tarjeta interactiva para dividir el total de un recibo o factura
///   entre varias personas en partes iguales o por ítems individuales/compartidos.
/// CÓMO FUNCIONA: Gestiona participantes y asignaciones, delega el cálculo exacto
///   a `ExpenseSplitterService` y reporta el cuadre total en tiempo real.
/// POR QUÉ EXISTE: Aplica SRP para el flujo de división de cuentas sin inflar
///   `DocumentStudioScreen`.
class DocumentExpenseSplitterCard extends StatefulWidget {
  const DocumentExpenseSplitterCard({
    super.key,
    required this.data,
    required this.onSummaryChanged,
  });

  final StructuredDocumentData data;
  final ValueChanged<ExpenseSplitSummary?> onSummaryChanged;

  @override
  State<DocumentExpenseSplitterCard> createState() =>
      _DocumentExpenseSplitterCardState();
}

class _DocumentExpenseSplitterCardState
    extends State<DocumentExpenseSplitterCard> {
  static const _splitter = ExpenseSplitterService();
  final _personCtrl = TextEditingController();
  final List<String> _people = ['Yo', 'Persona 2'];
  final Map<String, Set<String>> _assignments = {};
  ExpenseSplitMode _mode = ExpenseSplitMode.equal;

  @override
  void dispose() {
    _personCtrl.dispose();
    super.dispose();
  }

  ExpenseSplitSummary _compute() => _mode == ExpenseSplitMode.equal
      ? _splitter.splitEqually(data: widget.data, participants: _people)
      : _splitter.splitByItems(
          data: widget.data,
          participants: _people,
          itemAssignments: _assignments,
        );

  void _notifyParent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSummaryChanged(_compute());
    });
  }

  void _addPerson() {
    final name = _personCtrl.text.trim();
    if (name.isEmpty || _people.contains(name)) return;
    setState(() {
      _people.add(name);
      _personCtrl.clear();
    });
    _notifyParent();
  }

  void _removePerson(String name) {
    setState(() {
      _people.remove(name);
      for (final set in _assignments.values) {
        set.remove(name);
      }
    });
    _notifyParent();
  }

  void _toggleAssignment(String itemId, String person) {
    setState(() {
      final set = _assignments.putIfAbsent(itemId, () => <String>{});
      if (!set.add(person)) set.remove(person);
    });
    _notifyParent();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = _compute();
    final cur = widget.data.currency ?? '';

    return DocumentStudioCard(
      title: 'Dividir Gasto del Recibo',
      icon: Icons.group_rounded,
      accent: scheme.secondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _personCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Agregar persona (ej. Ana)',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _addPerson(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(onPressed: _addPerson, child: const Text('Añadir')),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in _people)
                InputChip(
                  label: Text(p),
                  onDeleted: _people.length > 1 ? () => _removePerson(p) : null,
                ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<ExpenseSplitMode>(
            segments: const [
              ButtonSegment(value: ExpenseSplitMode.equal, label: Text('Iguales'), icon: Icon(Icons.balance_rounded, size: 16)),
              ButtonSegment(value: ExpenseSplitMode.byItem, label: Text('Por ítems'), icon: Icon(Icons.checklist_rounded, size: 16)),
            ],
            selected: {_mode},
            onSelectionChanged: (sel) {
              setState(() => _mode = sel.first);
              _notifyParent();
            },
          ),
          if (_mode == ExpenseSplitMode.byItem && widget.data.items.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final item in widget.data.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${item.name} · $cur ${item.totalPrice.toStringAsFixed(2)}'.trim(),
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final p in _people)
                          FilterChip(
                            label: Text(p),
                            selected: (_assignments[item.id] ?? const {}).contains(p),
                            onSelected: (_) => _toggleAssignment(item.id, p),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          const Divider(height: 18),
          for (final share in summary.shares)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(child: Text(share.personName, style: theme.textTheme.bodyMedium)),
                  Text('$cur ${share.totalDue.toStringAsFixed(2)}'.trim(),
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const SizedBox(height: 6),
          DocumentMetricPill(
            label: summary.isBalanced ? 'Estado' : 'Sin asignar',
            value: summary.isBalanced
                ? 'Cuadrado ($cur ${summary.assignedTotal.toStringAsFixed(2)})'.trim()
                : '$cur ${summary.unassignedAmount.toStringAsFixed(2)}'.trim(),
            color: summary.isBalanced ? Colors.green.shade700 : scheme.error,
          ),
        ],
      ),
    );
  }
}
