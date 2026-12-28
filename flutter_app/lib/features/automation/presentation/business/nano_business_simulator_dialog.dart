// nano_business_simulator_dialog.dart
//
// QUÉ HACE:
// Diálogo interactivo para que cualquier comerciante pruebe cómo responde su vendedor IA
// antes de activar WhatsApp o Telegram, sin enviar mensajes ni crear pedidos falsos.
//
// CÓMO FUNCIONA:
// Separa etiquetas cortas de las consultas reales (con el nombre completo del producto) y
// evalúa en modo solo lectura vía [simulateBusinessTurn] dentro de [DialogContainerShell].
//
// POR QUÉ EXISTE:
// Evita truncar nombres de producto en las pruebas y ofrece una experiencia clara (< 195L, SRP).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../engine/business/business_facts.dart';
import '../../engine/messaging/tone_profile.dart';
import '../automation_visual_theme.dart';
import '../widgets/dialogs/dialog_container_shell.dart';
import 'nano_business_simulator_engine.dart';

class NanoBusinessSimulatorDialog extends StatefulWidget {
  const NanoBusinessSimulatorDialog({
    super.key,
    required this.facts,
    required this.tone,
  });

  final BusinessFacts facts;
  final ToneProfile tone;

  static Future<void> show(
    BuildContext context,
    BusinessFacts facts,
    ToneProfile tone,
  ) => showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (_) => NanoBusinessSimulatorDialog(facts: facts, tone: tone),
  );

  @override
  State<NanoBusinessSimulatorDialog> createState() => _SimulatorState();
}

class _SimulatorState extends State<NanoBusinessSimulatorDialog> {
  final _ctrl = TextEditingController();
  BusinessSimOutcome? _outcome;
  String? _selectedLabel;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _run(String query, {String? label}) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    _ctrl.text = clean;
    setState(() {
      _selectedLabel = label;
      _outcome = simulateBusinessTurn(
        query: clean,
        facts: widget.facts,
        tone: widget.tone,
      );
    });
  }

  Color _colorFor(BusinessSimSeverity s) => switch (s) {
    BusinessSimSeverity.auto => const Color(0xFF22C55E),
    BusinessSimSeverity.confirm => const Color(0xFFF59E0B),
    BusinessSimSeverity.human => const Color(0xFFEF4444),
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visual = AutomationVisual.of(context);
    final options = buildBusinessSimulatorOptions(widget.facts);
    final outcome = _outcome;
    final badgeColor = outcome == null ? cs.primary : _colorFor(outcome.severity);

    return DialogContainerShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: visual.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(CupertinoIcons.sparkles, color: visual.accent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Probar vendedor IA', style: TextStyle(color: visual.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
                      Text('Simulación local · no envía mensajes reales', style: TextStyle(color: visual.textMuted, fontSize: 11.5)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (v) => _run(v),
                    decoration: InputDecoration(
                      hintText: 'Escribe como un cliente…',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIcon: IconButton(
                        tooltip: 'Probar pregunta',
                        icon: const Icon(CupertinoIcons.paperplane_fill, size: 17),
                        onPressed: () => _run(_ctrl.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final opt in options)
                        ChoiceChip(
                          label: Text(opt.label, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 11.5)),
                          selected: _selectedLabel == opt.label,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => _run(opt.query, label: opt.label),
                        ),
                    ],
                  ),
                  if (outcome != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(outcome.badge, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: badgeColor)),
                          const SizedBox(height: 5),
                          Text(outcome.reply, style: const TextStyle(fontSize: 12.5, height: 1.35)),
                          if (outcome.note != null && outcome.note!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('Nota interna: ${outcome.note}', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
