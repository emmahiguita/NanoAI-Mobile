import 'package:flutter/material.dart';

import '../automation_visual_theme.dart';

/// QUÉ HACE: Componentes reutilizables de etiqueta (`RuleFieldLabel`) y campo de
/// texto (`RuleEditorField`) para el editor de reglas de automatización.
/// CÓMO FUNCIONA: Consume `AutomationVisual.of(context)` para respetar el tema claro/oscuro.
/// POR QUÉ: Evita duplicar campos entre las secciones de disparador y acción,
/// manteniendo cada archivo por debajo de 200 líneas.
class RuleFieldLabel extends StatelessWidget {
  const RuleFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: AutomationVisual.of(context).textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class RuleEditorField extends StatelessWidget {
  const RuleEditorField({
    super.key,
    required this.controller,
    required this.hint,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: visual.text, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: visual.textMuted, fontSize: 13),
        filled: true,
        fillColor: visual.inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: visual.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: visual.outline),
        ),
      ),
    );
  }
}
