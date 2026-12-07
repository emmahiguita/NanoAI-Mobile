// nano_qa_step_form_dialog.dart — Formulario modal para configurar un paso individual QA.
//
// QUÉ HACE:
// Permite elegir el tipo de acción [NanoQaAction], el objetivo (`target`), el valor
// (`value`) y el `timeoutMs` de un [NanoQaStep] individual.
//
// CÓMO FUNCIONA:
// Gestiona 3 [TextEditingController] con liberación determinista en `whenComplete`
// para evitar fugas de memoria al cerrar o cancelar el diálogo.
//
// POR QUÉ EXISTE:
// Separa el formulario por paso de la pantalla editora de lista (< 95 líneas, SRP).
library;

import 'package:flutter/material.dart';

import '../../engine/testing/nano_qa_step_runner.dart';

/// Abre el diálogo para crear o editar un único [NanoQaStep].
Future<NanoQaStep?> showNanoQaStepFormDialog(BuildContext context, NanoQaStep initial) {
  var action = initial.action;
  final targetCtrl = TextEditingController(text: initial.target);
  final valueCtrl = TextEditingController(text: initial.value);
  final timeoutCtrl = TextEditingController(text: initial.timeoutMs.toString());
  final retriesCtrl = TextEditingController(text: initial.retries.toString());

  return showDialog<NanoQaStep>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Configurar paso QA'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<NanoQaAction>(
                initialValue: action,
                decoration: const InputDecoration(labelText: 'Acción', isDense: true),
                items: [
                  for (final a in NanoQaAction.values)
                    DropdownMenuItem(value: a, child: Text(a.name)),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => action = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: targetCtrl,
                decoration: InputDecoration(
                  labelText: switch (action) {
                    NanoQaAction.callSuite => 'Nombre del script guardado',
                    NanoQaAction.extractText => 'resourceId del nodo a leer',
                    NanoQaAction.assertEquals => 'Valor real o {{variable}}',
                    NanoQaAction.ifVisible => 'Texto o resourceId a comprobar',
                    NanoQaAction.httpRequest => 'GET/POST https://url',
                    _ => 'Objetivo (texto, paquete o resourceId)',
                  },
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: valueCtrl,
                decoration: InputDecoration(
                  labelText: switch (action) {
                    NanoQaAction.extractText => 'Nombre de variable (sin llaves)',
                    NanoQaAction.assertEquals => 'Valor esperado exacto',
                    NanoQaAction.ifVisible => 'suiteThen o suiteThen|suiteElse',
                    NanoQaAction.httpRequest => 'varSalida o varSalida|{jsonBody}',
                    _ => 'Valor (texto a escribir o dirección swipe)',
                  },
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: timeoutCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Timeout (ms)', isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: retriesCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Reintentos (0-3)', isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(
              NanoQaStep(
                action: action,
                target: targetCtrl.text.trim(),
                value: valueCtrl.text.trim(),
                timeoutMs: int.tryParse(timeoutCtrl.text.trim()) ?? 5000,
                retries: (int.tryParse(retriesCtrl.text.trim()) ?? 0).clamp(0, 3),
              ),
            ),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    targetCtrl.dispose();
    valueCtrl.dispose();
    timeoutCtrl.dispose();
    retriesCtrl.dispose();
  });
}
