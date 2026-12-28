// guided_fact_dialog.dart
//
// QUÉ HACE: reúne la estructura visual compartida por los editores guiados.
// CÓMO: recibe campos, modo libre y acciones sin conocer el dato comercial.
// POR QUÉ: evita duplicar el layout responsivo y mantiene cada editor bajo 200 líneas.

import 'package:flutter/material.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';
import 'dialog_container_shell.dart';
import 'guided_fact_dialog_header.dart';

OutlineInputBorder _factInputBorder(Color color, [double width = 1.0]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );

/// Marco Material compacto que mantiene el formulario usable en ambas orientaciones.
class GuidedFactDialog extends StatelessWidget {
  const GuidedFactDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.isRawMode,
    required this.rawController,
    required this.rawHint,
    required this.guidedFields,
    required this.onToggleMode,
    required this.onSave,
  });

  final String title;
  final IconData icon;
  final bool isRawMode;
  final TextEditingController rawController;
  final String rawHint;
  final List<Widget> guidedFields;
  final VoidCallback onToggleMode;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final fill = visual.isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFF8FAFC);
    final idleBorder = _factInputBorder(visual.outline.withValues(alpha: 0.55));
    return DialogContainerShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GuidedFactDialogHeader(
            title: title,
            icon: icon,
            isRawMode: isRawMode,
            onToggleMode: onToggleMode,
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: isRawMode
                  ? TextField(
                      controller: rawController,
                      minLines: 4,
                      maxLines: 7,
                      cursorColor: visual.accent,
                      style: TextStyle(
                        color: visual.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                      decoration: InputDecoration(
                        hintText: rawHint,
                        hintStyle: TextStyle(
                          color: visual.textMuted.withValues(alpha: 0.6),
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: fill,
                        contentPadding: const EdgeInsets.all(14),
                        border: idleBorder,
                        enabledBorder: idleBorder,
                        focusedBorder: _factInputBorder(visual.accent, 1.6),
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: guidedFields,
                    ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(onPressed: onSave, child: const Text('Guardar')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo guiado con etiqueta externa superior y caja de alto contraste 100% legible.
class GuidedFactField extends StatelessWidget {
  const GuidedFactField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
  });

  final TextEditingController controller;
  final String label, hint;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final fill = visual.isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFF8FAFC);
    final idleBorder = _factInputBorder(visual.outline.withValues(alpha: 0.55));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: visual.text,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          minLines: 1,
          maxLines: 2,
          cursorColor: visual.accent,
          style: TextStyle(
            color: visual.text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 13,
              color: visual.textMuted.withValues(alpha: 0.58),
            ),
            filled: true,
            fillColor: fill,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            border: idleBorder,
            enabledBorder: idleBorder,
            focusedBorder: _factInputBorder(visual.accent, 1.5),
          ),
        ),
      ],
    );
  }
}
