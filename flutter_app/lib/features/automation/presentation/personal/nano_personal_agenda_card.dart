import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../personal_agent/application/persona_context.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/application/personal_owner_profile_editor.dart';
import '../../personal_agent/domain/personal_daily_agenda.dart';
import '../../personal_agent/domain/personal_agenda_day.dart';
import 'nano_personal_agenda_dialog.dart';
import 'nano_personal_agenda_view.dart';

part 'nano_personal_agenda_actions.part.dart';

/// Calendario editable por fecha que alimenta el contexto vivo existente.
class NanoPersonalAgendaCard extends ConsumerStatefulWidget {
  const NanoPersonalAgendaCard({super.key});
  @override
  ConsumerState<NanoPersonalAgendaCard> createState() =>
      _NanoPersonalAgendaCardState();
}

class _NanoPersonalAgendaCardState
    extends ConsumerState<NanoPersonalAgendaCard> {
  final _notes = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  Map<String, String> _facts = {};
  List<PersonalAgendaEntry> _entries = [];
  bool _enabled = true, _loading = true, _saving = false, _dirty = false;
  String? _status;
  bool _loadFailed = false;
  bool _repeatWeekly = false;
  int _calendarRevision = 0;
  String get _key => PersonalDailyAgenda.dateKey(_date);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final facts = await _loadOwnerAgendaFacts();
      if (!mounted) return;
      _facts = facts;
      setState(() {
        _selectDay();
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  void _selectDay() {
    final day = PersonalAgendaDay.forDate(_facts, _key);
    _notes.text = day.notes;
    _entries = [...day.entries];
    _enabled = day.enabled;
    final weekly = jsonDecode(_facts['agendaWeekly'] ?? '{}');
    _repeatWeekly =
        weekly is Map && weekly.containsKey(_date.weekday.toString());
    _dirty = false;
    _status = null;
  }

  Future<void> _pickDate([DateTime? selected]) async {
    if (_dirty) {
      final discard = await _confirmDiscardAgendaChanges(context);
      if (!mounted) return;
      if (!discard) {
        setState(() => _calendarRevision++);
        return;
      }
    }
    final picked =
        selected ?? await _pickAgendaDateFromCalendar(context, _date);
    if (picked == null || !mounted) return;
    setState(() {
      _date = picked;
      _selectDay();
    });
  }

  Future<void> _edit([int? index]) async {
    if (index == null && _entries.length >= 24) {
      setState(() => _status = 'Puedes añadir hasta 24 actividades por fecha.');
      return;
    }
    final result = await _promptAndUpsertAgendaEntry(context, _entries, index);
    if (!mounted) return;
    if (result.error != null) {
      setState(() => _status = result.error);
      return;
    }
    if (result.entries == null) return;
    setState(() {
      _entries = result.entries!;
      _dirty = true;
      _status = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = ref.read(personaContextProvider);
    final day = PersonalAgendaDay(
      enabled: _enabled,
      notes: _notes.text.trim(),
      entries: _entries,
    );
    setState(() {
      _saving = true;
      _status = null;
    });
    try {
      _facts = await _persistAgendaDay(
        facts: _facts,
        key: _key,
        date: _date,
        day: day,
        repeatWeekly: _repeatWeekly,
        refreshContext: store.refresh,
      );
      if (mounted) {
        setState(() {
          _dirty = false;
          _status = 'Agenda guardada para $_key.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _status = error is StateError
              ? error.message.toString()
              : 'No se pudo guardar la agenda. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LinearProgressIndicator();
    if (_loadFailed) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: const Text('No se pudo cargar la agenda.'),
        trailing: TextButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }
    return NanoPersonalAgendaView(
      date: _date,
      entries: _entries,
      notes: _notes,
      enabled: _enabled,
      saving: _saving,
      dirty: _dirty,
      status: _status,
      onDate: _pickDate,
      onDateSelected: (date) => _pickDate(date),
      calendarRevision: _calendarRevision,
      repeatWeekly: _repeatWeekly,
      onRepeatWeekly: (v) => setState(() {
        _repeatWeekly = v;
        _dirty = true;
      }),
      onAdd: () => _edit(),
      onEdit: _edit,
      onDelete: (index) => setState(() {
        _entries.removeAt(index);
        _dirty = true;
      }),
      onEnabled: (value) => setState(() {
        _enabled = value;
        _dirty = true;
      }),
      onNotes: (_) => setState(() => _dirty = true),
      onSave: _save,
    );
  }
}
