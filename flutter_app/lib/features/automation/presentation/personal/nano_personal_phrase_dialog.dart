// nano_personal_phrase_dialog.dart
// QUÉ HACE: Diálogo para crear/editar diálogos conversacionales con variantes en Nano Personal.
// CÓMO FUNCIONA: Gestiona disparador, variantes sintácticas y opciones de respuesta con selector blindado de tono.
// POR QUÉ: Previene la excepción "DropdownButton: There should be exactly one item with value: tranquilo" asegurando
// que cualquier tono existente esté siempre en el set de opciones sin duplicarse y manteniendo <= 200 líneas.
library;

import 'dart:convert';
import 'package:flutter/material.dart';
import '../../personal_agent/domain/persona_example.dart';
import '../automation_visual_theme.dart';

part 'nano_personal_phrase_dialog_view.part.dart';
part 'nano_personal_phrase_dialog_fields.part.dart';

class NanoPersonalPhraseDialog extends StatefulWidget {
  final PersonaExample? existing;
  const NanoPersonalPhraseDialog({super.key, this.existing});

  static Future<PersonaExample?> show(
    BuildContext context, [
    PersonaExample? existing,
  ]) => showDialog<PersonaExample>(
    context: context,
    useRootNavigator: true,
    builder: (_) => NanoPersonalPhraseDialog(existing: existing),
  );

  @override
  State<NanoPersonalPhraseDialog> createState() =>
      _NanoPersonalPhraseDialogState();
}

class _NanoPersonalPhraseDialogState extends State<NanoPersonalPhraseDialog> {
  static const _presetTags = [
    'Saludos',
    'Cotidiano',
    'Reencuentro',
    'Disponibilidad',
    'Planes',
    'Opinión',
    'Despedidas',
    'Cierre',
  ];
  late final TextEditingController _triggerCtrl, _inVariantsCtrl;
  late String _selectedTag;
  final List<TextEditingController> _respCtrls = [];
  final List<String> _respTones = [];
  final List<PersonaResponseOption?> _originalOptions = [];
  String? _error;

  List<String> get _availableTags =>
      <String>{..._presetTags, _selectedTag}.toList();

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _selectedTag = ex?.category.split('·').first.trim() ?? 'Saludos';
    _triggerCtrl = TextEditingController(text: ex?.displayTrigger ?? '');
    final inVars =
        ex?.incomingVariants.where((v) => v != ex.displayTrigger).toList() ??
        [];
    _inVariantsCtrl = TextEditingController(text: inVars.join(', '));
    final opts = ex?.responseOptions ?? [];
    if (opts.isNotEmpty) {
      for (final o in opts) {
        _respCtrls.add(TextEditingController(text: o.text));
        _originalOptions.add(o);
        _respTones.add(o.tone.trim().isNotEmpty ? o.tone.trim() : 'cotidiana');
      }
    } else {
      _respCtrls.add(TextEditingController(text: ex?.body ?? ''));
      _respTones.add('cotidiana');
      _originalOptions.add(null);
    }
  }

  @override
  void dispose() {
    _triggerCtrl.dispose();
    _inVariantsCtrl.dispose();
    for (final c in _respCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() => setState(() {
    _respCtrls.add(TextEditingController());
    _originalOptions.add(null);
    _respTones.add('cotidiana');
  });
  void _removeOption(int i) {
    if (_respCtrls.length <= 1) return;
    setState(() {
      _respCtrls.removeAt(i).dispose();
      _respTones.removeAt(i);
      _originalOptions.removeAt(i);
    });
  }

  void _save() {
    final trigger = _triggerCtrl.text.trim();
    final responses = <PersonaResponseOption>[];
    for (int i = 0; i < _respCtrls.length; i++) {
      final t = _respCtrls[i].text.trim();
      if (t.isNotEmpty) {
        responses.add(
          (_originalOptions[i] ?? const PersonaResponseOption(text: ''))
              .copyWith(text: t, tone: _respTones[i]),
        );
      }
    }
    if (trigger.isEmpty || responses.isEmpty) {
      setState(
        () => _error = 'Completa el mensaje entrante y al menos una respuesta.',
      );
      return;
    }

    final inVars = _inVariantsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s != trigger)
        .toList();
    final tone = {
      ...?widget.existing?.tone,
      'enabled': widget.existing?.tone['enabled'] ?? 'true',
      'kind': 'phrase',
      'category': _selectedTag,
      'incomingVariants': jsonEncode([trigger, ...inVars]),
      'variants': jsonEncode(responses.map((r) => r.text).toList()),
      'responses': jsonEncode(responses.map((r) => r.toMap()).toList()),
    };

    Navigator.of(context).pop(
      PersonaExample(
        id:
            widget.existing?.id ??
            DateTime.now().millisecondsSinceEpoch % 1000000,
        personaKey: widget.existing?.personaKey ?? 'owner',
        incomingText: trigger,
        body: responses.first.text,
        source: widget.existing?.source ?? 'manual',
        tone: tone,
      ),
    );
  }

  /// Delega la vista sin cambiar propiedad de controles ni persistencia.
  @override
  Widget build(BuildContext context) => _buildDialog(context);
}
