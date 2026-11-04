import 'package:flutter/material.dart';

import '../automation_visual_theme.dart';
import 'rule_edit_field_widgets.dart';

export 'rule_edit_field_widgets.dart' show RuleFieldLabel, RuleEditorField;

/// QUÉ HACE: Renderiza los controles de disparador (Hora/Días o App/Contacto/Keywords)
/// dentro del editor de reglas `RuleEditSheet`.
/// CÓMO FUNCIONA: Recibe el estado actual y callbacks del formulario padre sin
/// mutar directamente el registro de reglas.
/// POR QUÉ: Extrae la sección de disparadores para mantener `rule_edit_sheet.dart`
/// por debajo de 200 líneas con responsabilidades claras.
class RuleEditTriggerSection extends StatelessWidget {
  const RuleEditTriggerSection({
    super.key,
    required this.isTime,
    required this.isNotification,
    required this.timeLabel,
    required this.weekdays,
    required this.packageName,
    required this.contactController,
    required this.textMatchController,
    required this.excludedContactController,
    required this.onPickTime,
    required this.onToggleWeekday,
    required this.onPackageChanged,
  });

  final bool isTime;
  final bool isNotification;
  final String timeLabel;
  final Set<int> weekdays;
  final String? packageName;
  final TextEditingController contactController;
  final TextEditingController textMatchController;
  final TextEditingController excludedContactController;
  final VoidCallback onPickTime;
  final void Function(int day, bool selected) onToggleWeekday;
  final ValueChanged<String?> onPackageChanged;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    if (isTime) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const RuleFieldLabel('Hora'),
          InkWell(
            onTap: onPickTime,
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
                  Icon(Icons.schedule_rounded, size: 18, color: visual.accent),
                  const SizedBox(width: 10),
                  Text(
                    timeLabel,
                    style: TextStyle(
                      color: visual.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: visual.textMuted,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const RuleFieldLabel('Días (vacío = todos los días)'),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final day in const [
                (1, 'Lun'),
                (2, 'Mar'),
                (3, 'Mié'),
                (4, 'Jue'),
                (5, 'Vie'),
                (6, 'Sáb'),
                (7, 'Dom'),
              ])
                FilterChip(
                  label: Text(day.$2),
                  selected: weekdays.contains(day.$1),
                  onSelected: (on) => onToggleWeekday(day.$1, on),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      );
    }

    if (isNotification) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const RuleFieldLabel('Aplicación'),
          DropdownButtonFormField<String?>(
            initialValue: packageName,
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
              const DropdownMenuItem(
                value: null,
                child: Text('Cualquier aplicación (Any)'),
              ),
              const DropdownMenuItem(
                value: 'com.whatsapp',
                child: Text('WhatsApp'),
              ),
              const DropdownMenuItem(
                value: 'com.whatsapp.w4b',
                child: Text('WhatsApp Business'),
              ),
              if (packageName != null &&
                  packageName != 'com.whatsapp' &&
                  packageName != 'com.whatsapp.w4b')
                DropdownMenuItem(value: packageName, child: Text(packageName!)),
            ],
            onChanged: onPackageChanged,
          ),
          const SizedBox(height: 12),
          const RuleFieldLabel('Contacto (vacío = cualquier contacto)'),
          RuleEditorField(controller: contactController, hint: 'Juan'),
          const SizedBox(height: 12),
          const RuleFieldLabel(
            'Palabras clave / Keywords (vacío = cualquier texto)',
          ),
          RuleEditorField(
            controller: textMatchController,
            hint: 'ej: noche, precio, salir (separadas por comas)',
          ),
          const SizedBox(height: 12),
          const RuleFieldLabel('Excluir Contactos / Palabras (opcional)'),
          RuleEditorField(
            controller: excludedContactController,
            hint: 'ej: Mamá, Jefe, Grupo (separados por comas)',
          ),
          const SizedBox(height: 16),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        'El disparo de esta regla aún no tiene editor: se conserva tal cual.',
        style: TextStyle(color: visual.textMuted, fontSize: 12),
      ),
    );
  }
}
