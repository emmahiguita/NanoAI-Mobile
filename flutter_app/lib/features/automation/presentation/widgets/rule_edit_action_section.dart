import 'package:flutter/material.dart';

import '../../engine/scheduling/scheduled_rule.dart';
import '../automation_visual_theme.dart';
import 'rule_edit_trigger_section.dart';

/// QUÉ HACE: Renderiza la sección de acción, mensaje/recordatorio, respuesta
/// dinámica con IA y selector de archivo dentro de `RuleEditSheet`.
/// CÓMO FUNCIONA: Muestra el campo de mensaje también para `RuleAction.notify`
/// (como nota o recordatorio del aviso propio de Nano) para que al editar una
/// regla de aviso nunca se pierda su texto personalizado.
/// POR QUÉ: Corrige el defecto en el que editar una regla `notify` ocultaba y
/// borraba `rule.message`, manteniendo el archivo bajo 200 líneas.
class RuleEditActionSection extends StatelessWidget {
  const RuleEditActionSection({
    super.key,
    required this.action,
    required this.recipients,
    required this.messageController,
    required this.dynamicReply,
    required this.mediaName,
    required this.onActionChanged,
    required this.onDynamicReplyChanged,
    required this.onPickMedia,
  });

  final RuleAction action;
  final List<ScheduledMessageRecipient> recipients;
  final TextEditingController messageController;
  final bool dynamicReply;
  final String mediaName;
  final ValueChanged<RuleAction> onActionChanged;
  final ValueChanged<bool> onDynamicReplyChanged;
  final VoidCallback onPickMedia;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final labelText = switch (action) {
      RuleAction.notify => 'Nota o recordatorio del aviso (opcional)',
      RuleAction.sendMedia => 'Texto del mensaje (caption)',
      RuleAction.sendMessage => 'Texto exacto del mensaje',
      RuleAction.draft => 'Texto base del borrador',
      RuleAction.reply => 'Texto de la respuesta',
    };
    final hintText = switch (action) {
      RuleAction.notify => 'Ej: Revisar pedido urgente o recordar llamada',
      RuleAction.sendMedia => 'Aquí tienes el catálogo',
      _ => 'Estoy ocupado, te respondo luego',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (action == RuleAction.sendMessage && recipients.isNotEmpty) ...[
          const RuleFieldLabel('Destinatarios verificados'),
          Text(
            recipients.map((recipient) => recipient.name).join(', '),
            style: TextStyle(color: visual.text, fontSize: 13),
          ),
          const SizedBox(height: 12),
        ],
        const RuleFieldLabel('Acción'),
        DropdownButtonFormField<RuleAction>(
          initialValue: action,
          dropdownColor: visual.surface,
          style: TextStyle(color: visual.text, fontSize: 14),
          decoration: InputDecoration(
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
          items: [
            for (final item in RuleAction.values)
              DropdownMenuItem(value: item, child: Text(item.label)),
          ],
          onChanged: (selected) {
            if (selected != null) onActionChanged(selected);
          },
        ),
        const SizedBox(height: 12),
        RuleFieldLabel(labelText),
        RuleEditorField(
          controller: messageController,
          hint: hintText,
          maxLines: 3,
        ),
        if (action == RuleAction.reply) ...[
          const SizedBox(height: 4),
          CheckboxListTile(
            value: dynamicReply,
            onChanged: (v) => onDynamicReplyChanged(v ?? dynamicReply),
            title: const Text(
              'Respuesta dinámica con IA local',
              style: TextStyle(fontSize: 13),
            ),
            subtitle: const Text(
              'Sin texto fijo: el motor redacta según la conversación real.',
              style: TextStyle(fontSize: 11),
            ),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
          ),
        ],
        if (action == RuleAction.sendMedia) ...[
          const SizedBox(height: 12),
          const RuleFieldLabel('Archivo (catálogo fijo)'),
          InkWell(
            onTap: onPickMedia,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: visual.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: visual.outline),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.attach_file_rounded,
                    size: 18,
                    color: visual.accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      mediaName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: visual.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Cambiar',
                    style: TextStyle(color: visual.accent, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
