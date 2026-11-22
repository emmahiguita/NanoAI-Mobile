import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../personal_agent/application/persona_context.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/application/personal_owner_profile_editor.dart';
import '../../personal_agent/domain/personal_agenda_day.dart';
import '../automation_visual_theme.dart';
import 'nano_personal_tab_padding.dart';

/// Pausa de envíos persistida en el perfil y evaluada antes de cada despacho.
/// Presenta una tarjeta Material 3 con iconografía limpia sin contenedor de fondo.
class NanoPersonalQuietHoursCard extends ConsumerStatefulWidget {
  const NanoPersonalQuietHoursCard({super.key});
  @override
  ConsumerState<NanoPersonalQuietHoursCard> createState() => _QuietHoursState();
}

class _QuietHoursState extends ConsumerState<NanoPersonalQuietHoursCard> {
  bool _enabled = false, _busy = true, _failed = false;
  int _start = 1380, _end = 360;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final owners = await PersonaRepository.instance.listPersonas(
        rethrowFailures: true,
      );
      if (!mounted) return;
      final facts =
          owners.where((p) => p.personaKey == 'owner').firstOrNull?.facts ?? {};
      setState(() {
        _enabled = facts['quietHoursEnabled'] == 'true';
        _start = int.tryParse(facts['quietHoursStart'] ?? '') ?? 1380;
        _end = int.tryParse(facts['quietHoursEnd'] ?? '') ?? 360;
        _busy = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _save(bool enabled, int start, int end) async {
    setState(() => _busy = true);
    try {
      await PersonalOwnerProfileEditor.update({
        'quietHoursEnabled': '$enabled',
        'quietHoursStart': '$start',
        'quietHoursEnd': '$end',
      });
      await ref.read(personaContextProvider).refresh();
      if (mounted) {
        setState(() {
          _enabled = enabled;
          _start = start;
          _end = end;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar la pausa.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(bool start) async {
    final minutes = start ? _start : _end;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (time == null || !mounted) return;
    final next = time.hour * 60 + time.minute;
    await _save(_enabled, start ? next : _start, start ? _end : next);
  }

  /// Construye la tarjeta M3 con icono limpio sin fondo y espaciado uniforme.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);
    return NanoPersonalM3Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          TextButton(
            onPressed: _load,
            child: const Text('No se pudo cargar la pausa. Reintentar'),
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SizedBox.square(
                  dimension: 24,
                  child: Center(
                    child: Icon(
                      CupertinoIcons.moon,
                      color: visual.text,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pausar envíos en este horario',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: visual.text,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hora local. Durante la pausa las respuestas quedan para revisión.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: visual.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: _enabled,
                onChanged: _busy ? null : (v) => _save(v, _start, _end),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(true),
                icon: const Icon(CupertinoIcons.clock, size: 16),
                label: Text('Desde ${PersonalAgendaEntry.clock(_start)}'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(false),
                icon: const Icon(CupertinoIcons.clock, size: 16),
                label: Text('Hasta ${PersonalAgendaEntry.clock(_end)}'),
              ),
            ],
          ),
          if (_enabled && _start == _end) ...[
            const SizedBox(height: 8),
            Text(
              'Horas iguales: pausa durante todo el día.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: visual.textMuted,
              ),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }
}
