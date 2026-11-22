// QUÉ: edita el nombre comercial real usado por el agente de Negocios.
// CÓMO: valida una entrada corta y la devuelve a la capa de persistencia.
// POR QUÉ: evita respuestas genéricas o nombres inventados en WhatsApp.
library;

import 'package:flutter/material.dart';

import '../../automation_visual_theme.dart';
import 'dialog_container_shell.dart';

class BusinessNameEditDialog extends StatefulWidget {
  const BusinessNameEditDialog({super.key, required this.initial});

  final String initial;

  @override
  State<BusinessNameEditDialog> createState() => _BusinessNameEditDialogState();
}

class _BusinessNameEditDialogState extends State<BusinessNameEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final fillColor = visual.isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFF8FAFC);
    return DialogContainerShell(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nombre del negocio',
              style: TextStyle(
                color: visual.text,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Nano lo usará al saludar y presentar tu marca.',
              style: TextStyle(color: visual.textMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Text(
              'Nombre comercial',
              style: TextStyle(
                color: visual.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 80,
              minLines: 1,
              maxLines: 2,
              cursorColor: visual.accent,
              textInputAction: TextInputAction.done,
              style: TextStyle(
                color: visual.text,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
              decoration: InputDecoration(
                hintText: 'Ej. Emmanuel · Desarrollo Mobile Flutter & Kotlin',
                hintStyle: TextStyle(
                  color: visual.textMuted.withValues(alpha: 0.6),
                  fontSize: 13.5,
                ),
                filled: true,
                fillColor: fillColor,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: visual.outline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(
                    color: visual.outline.withValues(alpha: 0.55),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(
                    color: visual.outline.withValues(alpha: 0.85),
                    width: 1.2,
                  ),
                ),
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: visual.textMuted),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _save, child: const Text('Guardar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _save() => Navigator.of(context).pop(_controller.text.trim());
}
