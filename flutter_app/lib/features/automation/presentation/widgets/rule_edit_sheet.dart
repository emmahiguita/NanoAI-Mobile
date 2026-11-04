import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../engine/scheduling/scheduled_rule.dart';
import '../../engine/scheduling/trigger.dart';
import '../automation_visual_theme.dart';
import 'rule_edit_action_section.dart';
import 'rule_edit_trigger_section.dart';
import 'rule_edit_validator.dart';

/// QUÉ HACE: Hoja modal de edición estructurada de una [ScheduledRule] existente.
/// CÓMO FUNCIONA: Delega las secciones de disparador y acción en
/// [RuleEditTriggerSection] y [RuleEditActionSection] y la validación en
/// [RuleEditValidator], preservando `rule.message` en reglas `RuleAction.notify`.
/// POR QUÉ: Evita que editar una regla de aviso borre su texto personalizado y
/// mantiene el archivo por debajo de 200 líneas.
class RuleEditSheet extends StatefulWidget {
  const RuleEditSheet({super.key, required this.rule});

  final ScheduledRule rule;

  @override
  State<RuleEditSheet> createState() => _RuleEditSheetState();
}

class _RuleEditSheetState extends State<RuleEditSheet> {
  late RuleAction _action;
  late final TextEditingController _message;
  late final TextEditingController _contact;
  late final TextEditingController _textMatch;
  late final TextEditingController _excludedContact;
  late TimeOfDay _time;
  late Set<int> _weekdays;
  late bool _dynamicReply;
  String? _packageName;
  String? _newMediaPath;
  String? _error;

  ScheduledRule get rule => widget.rule;
  bool get _isTime => rule.trigger is TimeTrigger;
  bool get _isNotification => rule.trigger is NotificationTrigger;

  @override
  void initState() {
    super.initState();
    _action = rule.action;
    _message = TextEditingController(text: rule.message);
    _dynamicReply = rule.dynamicReply;
    final time = rule.trigger is TimeTrigger ? rule.trigger as TimeTrigger : null;
    _time = TimeOfDay(hour: time?.hour ?? 9, minute: time?.minute ?? 0);
    _weekdays = Set.of(time?.weekdays ?? const <int>{});
    final notif = rule.trigger is NotificationTrigger
        ? rule.trigger as NotificationTrigger
        : null;
    _packageName = notif?.packageName;
    _contact = TextEditingController(text: notif?.senderMatch ?? '');
    _textMatch = TextEditingController(text: notif?.textMatch ?? '');
    _excludedContact = TextEditingController(
      text: notif?.excludedSenderMatch ?? '',
    );
  }

  @override
  void dispose() {
    _message.dispose();
    _contact.dispose();
    _textMatch.dispose();
    _excludedContact.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _pickMedia() async {
    final picked = await FilePicker.pickFiles(type: FileType.any);
    final file = picked?.files.single;
    if (file == null || file.path == null) return;
    setState(() => _newMediaPath = file.path);
  }

  Future<void> _save() async {
    final res = await RuleEditValidator.validateAndBuild(
      original: rule,
      action: _action,
      time: _time,
      weekdays: _weekdays,
      packageName: _packageName,
      contactText: _contact.text,
      textMatchText: _textMatch.text,
      excludedContactText: _excludedContact.text,
      messageText: _message.text,
      dynamicReply: _dynamicReply,
      newMediaPath: _newMediaPath,
    );
    if (!mounted) return;
    if (res.error != null) {
      setState(() => _error = res.error);
      return;
    }
    Navigator.of(context).pop(res.rule);
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final danger = NanoThemeExtension.of(context).colors.danger;
    final timeLabel =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    final mediaName = _newMediaPath == null
        ? (rule.mediaPath?.split('/').last ?? 'sin archivo')
        : _newMediaPath!.split('/').last;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar regla',
              style: TextStyle(
                color: visual.text,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'ID ${rule.id}',
              style: TextStyle(color: visual.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 20),
            RuleEditTriggerSection(
              isTime: _isTime,
              isNotification: _isNotification,
              timeLabel: timeLabel,
              weekdays: _weekdays,
              packageName: _packageName,
              contactController: _contact,
              textMatchController: _textMatch,
              excludedContactController: _excludedContact,
              onPickTime: _pickTime,
              onToggleWeekday: (day, on) => setState(() {
                if (on) {
                  _weekdays.add(day);
                } else {
                  _weekdays.remove(day);
                }
              }),
              onPackageChanged: (pkg) => setState(() => _packageName = pkg),
            ),
            RuleEditActionSection(
              action: _action,
              recipients: rule.recipients,
              messageController: _message,
              dynamicReply: _dynamicReply,
              mediaName: mediaName,
              onActionChanged: (a) => setState(() => _action = a),
              onDynamicReplyChanged: (v) => setState(() => _dynamicReply = v),
              onPickMedia: _pickMedia,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: danger, fontSize: 12, height: 1.35),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Guardar cambios'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
