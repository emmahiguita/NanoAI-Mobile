part of 'nano_personal_agenda_card.dart';

/// Diálogos auxiliares de confirmación y selección de fecha para [NanoPersonalAgendaCard].
Future<bool> _confirmDiscardAgendaChanges(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cambios sin guardar'),
      content: const Text(
        'Guarda la agenda antes de cambiar de fecha o descarta estos cambios.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Volver'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Descartar'),
        ),
      ],
    ),
  );
  return discard == true;
}

/// Abre el selector de fecha nativo cuando no viene una fecha preseleccionada.
Future<DateTime?> _pickAgendaDateFromCalendar(
  BuildContext context,
  DateTime initialDate,
) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: DateTime(2020),
  lastDate: DateTime(2100),
  helpText: 'Fecha de la agenda',
);

/// Actualiza el mapa semanal en memoria tras guardar el día actual.
Map<String, String> _mergeSavedAgendaFacts(
  Map<String, String> facts,
  String key,
  DateTime date,
  PersonalAgendaDay day,
  bool repeatWeekly,
) {
  final calendar = PersonalAgendaDay.calendar(facts)..[key] = day.toJson();
  final weekly = Map<String, dynamic>.from(
    jsonDecode(facts['agendaWeekly'] ?? '{}') as Map,
  );
  if (repeatWeekly) {
    weekly[date.weekday.toString()] = day.toJson();
  } else {
    weekly.remove(date.weekday.toString());
  }
  return {
    ...facts,
    'agendaCalendar': jsonEncode(calendar),
    'agendaWeekly': jsonEncode(weekly),
  };
}

/// Carga los hechos del perfil propietario desde SQLite.
Future<Map<String, String>> _loadOwnerAgendaFacts() async {
  final rows = await PersonaRepository.instance.listPersonas(
    rethrowFailures: true,
  );
  return rows.where((p) => p.personaKey == 'owner').firstOrNull?.facts ?? {};
}

/// Valida cruces de horario e inserta o reemplaza una entrada ordenada.
List<PersonalAgendaEntry>? _upsertAgendaEntry(
  List<PersonalAgendaEntry> current,
  PersonalAgendaEntry entry,
  int? index,
) {
  final others = [...current];
  if (index != null) others.removeAt(index);
  if (others.any(entry.conflictsWith)) return null;
  return [...others, entry]..sort((a, b) => a.start.compareTo(b.start));
}

/// Persiste el día de agenda, actualiza el mapa en memoria y refresca el contexto.
Future<Map<String, String>> _persistAgendaDay({
  required Map<String, String> facts,
  required String key,
  required DateTime date,
  required PersonalAgendaDay day,
  required bool repeatWeekly,
  required Future<void> Function() refreshContext,
}) async {
  await PersonalOwnerProfileEditor.updateAgendaDay(
    key,
    day,
    repeatWeekly: repeatWeekly,
  );
  final nextFacts = _mergeSavedAgendaFacts(facts, key, date, day, repeatWeekly);
  await refreshContext();
  return nextFacts;
}

/// Abre el diálogo de entrada y devuelve la lista ordenada o un mensaje de cruce.
Future<({List<PersonalAgendaEntry>? entries, String? error})>
_promptAndUpsertAgendaEntry(
  BuildContext context,
  List<PersonalAgendaEntry> current,
  int? index,
) async {
  final entry = await showPersonalAgendaEntryDialog(
    context,
    existing: index == null ? null : current[index],
    others: [
      for (var i = 0; i < current.length; i++)
        if (i != index) current[i],
    ],
  );
  if (entry == null) return (entries: null, error: null);
  final next = _upsertAgendaEntry(current, entry, index);
  if (next == null) {
    return (
      entries: null,
      error: 'Ese horario se cruza con otra actividad. Edita las horas.',
    );
  }
  return (entries: next, error: null);
}
