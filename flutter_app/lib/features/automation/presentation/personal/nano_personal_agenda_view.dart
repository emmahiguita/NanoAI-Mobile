import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../personal_agent/domain/personal_agenda_day.dart';
import '../automation_visual_theme.dart';
import 'nano_personal_liquid_controls.dart';
import 'nano_personal_tab_padding.dart';

/// Presentación flexible del calendario y sus tramos con tipografía Material 3.
class NanoPersonalAgendaView extends StatelessWidget {
  const NanoPersonalAgendaView({
    super.key,
    required this.date,
    required this.entries,
    required this.notes,
    required this.enabled,
    required this.saving,
    required this.dirty,
    required this.status,
    required this.onDate,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onEnabled,
    required this.onNotes,
    required this.onSave,
    this.onDateSelected,
    this.repeatWeekly = false,
    this.calendarRevision = 0,
    this.onRepeatWeekly,
  });
  final DateTime date;
  final List<PersonalAgendaEntry> entries;
  final TextEditingController notes;
  final bool enabled, saving, dirty;
  final String? status;
  final VoidCallback onDate, onAdd, onSave;
  final ValueChanged<int> onEdit, onDelete;
  final ValueChanged<bool> onEnabled;
  final ValueChanged<String> onNotes;
  final ValueChanged<DateTime>? onDateSelected;
  final bool repeatWeekly;
  final int calendarRevision;
  final ValueChanged<bool>? onRepeatWeekly;

  /// Construye la vista de agenda con estilos de texto M3 y espaciados claros.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);
    final bodySmallMuted = theme.textTheme.bodySmall?.copyWith(
      color: visual.textMuted,
      height: 1.35,
    );
    final titleSmallSemi = theme.textTheme.titleSmall?.copyWith(
      color: visual.text,
      fontWeight: FontWeight.w600,
    );
    final dateLabel = MaterialLocalizations.of(context).formatFullDate(date);
    final day = PersonalAgendaDay(entries: entries);
    return NanoPersonalM3Card(
      children: [
        Text(
          'Mi calendario y horarios',
          style: theme.textTheme.titleMedium?.copyWith(
            color: visual.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (onDateSelected != null)
          CalendarDatePicker(
            key: ValueKey('$date|$calendarRevision'),
            initialDate: date,
            firstDate: DateTime(2020),
            lastDate: DateTime(2100),
            onDateChanged: (value) {
              if (!saving) onDateSelected!(value);
            },
          )
        else
          OutlinedButton.icon(
            onPressed: saving ? null : onDate,
            icon: const Icon(CupertinoIcons.calendar, size: 17),
            label: Text(dateLabel),
          ),
        Text(
          'Elige una fecha y añade tus actividades con hora de inicio y fin. Se usa la hora local del teléfono.',
          style: bodySmallMuted,
        ),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Sin actividades por horas para esta fecha.',
              style: bodySmallMuted,
            ),
          ),
        for (var index = 0; index < entries.length; index++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entries[index].title, style: titleSmallSemi),
            subtitle: Text(
              day.segmentsFor(entries[index]).isEmpty
                  ? 'Turno cubierto por pausas de comida'
                  : day
                        .segmentsFor(entries[index])
                        .map(
                          (e) =>
                              '${PersonalAgendaEntry.clock(e.start)} – ${PersonalAgendaEntry.clock(e.end)}',
                        )
                        .join(' / '),
              style: bodySmallMuted,
            ),
            onTap: saving ? null : () => onEdit(index),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Editar actividad',
                  onPressed: saving ? null : () => onEdit(index),
                  icon: const Icon(CupertinoIcons.pencil, size: 18),
                ),
                IconButton(
                  tooltip: 'Eliminar actividad',
                  onPressed: saving ? null : () => onDelete(index),
                  icon: const Icon(CupertinoIcons.trash, size: 18),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: saving ? null : onAdd,
          icon: const Icon(CupertinoIcons.add, size: 17),
          label: const Text('Añadir actividad'),
        ),
        const SizedBox(height: 8),
        Text(
          'Añade desayuno, almuerzo y cena con tus horas reales. '
          'Esas pausas tienen prioridad dentro del turno de trabajo; '
          'al editar el trabajo conservas el inicio y fin originales.',
          style: bodySmallMuted,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: notes,
          enabled: !saving,
          minLines: 2,
          maxLines: 4,
          maxLength: 1000,
          onChanged: onNotes,
          decoration: const InputDecoration(
            labelText: 'Notas para esta fecha',
            hintText: 'Información adicional que quieras compartir.',
          ),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: enabled,
          onChanged: saving ? null : onEnabled,
          title: Text(
            'Usar esta fecha al responder a mis contactos',
            style: titleSmallSemi,
          ),
        ),
        if (onRepeatWeekly != null)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: repeatWeekly,
            title: Text(
              'Repetir este horario cada semana',
              style: titleSmallSemi,
            ),
            subtitle: Text(
              'En el mismo día de la semana de la fecha seleccionada.',
              style: bodySmallMuted,
            ),
            onChanged: saving ? null : onRepeatWeekly,
          ),
        Text(
          'Un horario vacío no significa que estés libre ni autoriza a aceptar invitaciones.',
          style: bodySmallMuted,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: NanoGlassButton(
            onPressed: saving ? null : onSave,
            icon: CupertinoIcons.checkmark_alt,
            label: saving ? 'Guardando…' : 'Guardar agenda',
          ),
        ),
        if (dirty) Text('Tienes cambios sin guardar.', style: bodySmallMuted),
        if (status != null) Text(status!, style: bodySmallMuted),
      ],
    );
  }
}
