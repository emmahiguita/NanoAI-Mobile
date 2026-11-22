import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/nano_motion_progress_expressions.dart';
import '../../personal_agent/application/persona_context.dart';
import '../../personal_agent/application/personal_owner_profile_editor.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/domain/personal_daily_agenda.dart';
import '../automation_visual_theme.dart';
import 'adaptive_personal_fields.dart';
import 'nano_personal_tab_padding.dart';

/// QUÉ: preferencias estables y estado diario editables, conectados al contexto.
/// CÓMO: guarda por la cola del perfil; editar otra opción no renueva el estado.
/// POR QUÉ: el estado de ayer no debe reaparecer como actividad actual.
class NanoPersonalOwnerContextCard extends ConsumerStatefulWidget {
  const NanoPersonalOwnerContextCard({super.key});
  @override
  ConsumerState<NanoPersonalOwnerContextCard> createState() =>
      _OwnerContextState();
}

class _OwnerContextState extends ConsumerState<NanoPersonalOwnerContextCard> {
  final _preferences = TextEditingController(),
      _daily = TextEditingController();
  String _date = '', _feedback = '';
  bool _allowCloudMedia = false;
  bool _loading = true, _saving = false, _editedDaily = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _preferences.dispose();
    _daily.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await PersonaRepository.instance.listPersonas(
        rethrowFailures: true,
      );
      if (!mounted) return;
      final facts =
          rows.where((p) => p.personaKey == 'owner').firstOrNull?.facts ?? {};
      setState(() {
        _preferences.text = facts['preferences'] ?? '';
        _daily.text = facts['dailyStatus'] ?? '';
        _date = facts['dailyStatusDate'] ?? '';
        _allowCloudMedia = facts['allowCloudMedia'] == 'true';
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final context = ref.read(personaContextProvider);
    final date = _editedDaily
        ? PersonalDailyAgenda.dateKey(DateTime.now())
        : _date;
    setState(() => _saving = true);
    try {
      await PersonalOwnerProfileEditor.update({
        'preferences': _preferences.text.trim(),
        'allowCloudMedia': '$_allowCloudMedia',
        if (_editedDaily) 'dailyStatus': _daily.text.trim(),
        if (_editedDaily) 'dailyStatusDate': date,
      });
      await context.refresh();
      if (mounted) {
        setState(() {
          _date = date;
          _editedDaily = false;
          _feedback = 'Información guardada.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _feedback = 'No se pudo guardar. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Construye la tarjeta de preferencias con jerarquía tipográfica M3 y espaciado uniforme.
  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const NanoProgressStateBar(
        label: 'Cargando preferencias personales',
      );
    }
    if (_failed) {
      return TextButton(
        onPressed: _load,
        child: const Text('Reintentar carga de preferencias'),
      );
    }
    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);
    final today = PersonalDailyAgenda.dateKey(DateTime.now());
    final bodySmallMuted = theme.textTheme.bodySmall?.copyWith(
      color: visual.textMuted,
      height: 1.35,
    );
    return NanoPersonalM3Card(
      children: [
        Text(
          'Mis preferencias y estado de hoy',
          style: theme.textTheme.titleMedium?.copyWith(
            color: visual.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        AdaptivePersonalFields(
          children: [
            TextField(
              controller: _preferences,
              enabled: !_saving,
              minLines: 2,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Preferencias para responder',
                hintText:
                    'Qué planes te gustan, cómo prefieres coordinar y qué no quieres prometer.',
              ),
            ),
            TextField(
              controller: _daily,
              enabled: !_saving,
              minLines: 1,
              maxLines: 3,
              maxLength: 250,
              onChanged: (_) => setState(() => _editedDaily = true),
              decoration: const InputDecoration(
                labelText: 'Estado que declaro para hoy',
                hintText: 'Estoy ocupado hasta las 5; hoy no puedo salir.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _editedDaily || _date == today
              ? 'El estado se usa solo hoy, junto con tu agenda.'
              : _date.isEmpty
              ? 'Sin estado diario vigente.'
              : 'Estado anterior ($_date): no se usa como estado de hoy.',
          style: bodySmallMuted,
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Permitir Gemini para comprender adjuntos',
            style: theme.textTheme.titleSmall?.copyWith(
              color: visual.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Usa el modelo y la clave del Hub si la lectura local no basta. '
            'Envía el archivo a esa API y respeta el modo solo local.',
            style: bodySmallMuted,
          ),
          value: _allowCloudMedia,
          onChanged: _saving
              ? null
              : (value) => setState(() => _allowCloudMedia = value),
        ),
        const SizedBox(height: 8),
        NanoPersonalSaveAction(
          saving: _saving,
          label: 'Guardar preferencias y estado',
          onPressed: _save,
          status: _feedback,
        ),
      ],
    );
  }
}
