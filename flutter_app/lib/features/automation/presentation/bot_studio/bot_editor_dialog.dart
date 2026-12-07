// bot_editor_dialog.dart — Modal interactivo para configurar identidad, canales, skills y RBAC.
// QUÉ HACE: Edita nombre, propósito/objetivo, rol, canales, calidez del tono y skills del bot.
// CÓMO FUNCIONA: Al guardar sincroniza automáticamente `BotPermissions.forSkills` y `goal`
//   para que las habilidades seleccionadas sean ejecutables en `BotCapabilityRouter`.
// POR QUÉ EXISTE: Elimina el desfase entre skills elegidas y permisos RBAC (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../application/bot/bot_skills_catalog.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_permissions.dart';
import '../../domain/bot/bot_role.dart';
import '../../engine/messaging/tone_profile.dart';
import 'bot_skills_selector.dart';

/// Modal interactivo compacto estilo iOS/M3 para configurar un [BotDefinition].
class BotEditorDialog extends StatefulWidget {
  const BotEditorDialog({super.key, required this.bot});
  final BotDefinition bot;

  static Future<BotDefinition?> show(BuildContext context, BotDefinition bot) =>
      showNanoGlassWindow<BotDefinition>(
        context: context,
        builder: (_) => BotEditorDialog(bot: bot),
      );

  @override
  State<BotEditorDialog> createState() => _BotEditorDialogState();
}

class _BotEditorDialogState extends State<BotEditorDialog> {
  static const _channelOptions = [
    ('whatsapp', 'WhatsApp'),
    ('whatsapp_business', 'W. Business'),
    ('telegram', 'Telegram'),
    ('telegram_bot', 'Telegram Bot API'),
    ('app_ui', 'App UI'),
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late BotRole _role;
  late ToneWarmth _warmth;
  late List<String> _skillIds;
  late Set<String> _channels;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.bot.name);
    _descCtrl = TextEditingController(text: widget.bot.description);
    _role = widget.bot.role;
    _warmth = widget.bot.tone.warmth;
    _skillIds = widget.bot.skillIds.isNotEmpty
        ? List.of(widget.bot.skillIds)
        : BotSkillsCatalog.defaultSkillsForRole(widget.bot.role);
    _channels = widget.bot.channels.isNotEmpty
        ? Set.of(widget.bot.channels)
        : {'whatsapp', 'app_ui'};
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _onSave() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final desc = _descCtrl.text.trim();
    final updated = widget.bot.copyWith(
      name: name,
      role: _role,
      description: desc,
      goal: desc.isNotEmpty ? desc : _role.defaultGoal,
      channels: _channels.isEmpty ? const ['app_ui'] : _channels.toList(),
      tone: widget.bot.tone.copyWith(warmth: _warmth),
      skillIds: _skillIds,
      permissions: BotPermissions.forSkills(
        skillIds: _skillIds,
        allowPaymentCreation: _role == BotRole.sales,
      ),
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).pop(updated);
  }

  InputDecoration _fieldDecoration(String label) => InputDecoration(
    labelText: label,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.of(context).viewInsets;
    final labelStyle = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, insets.bottom + 14),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.bot.id.startsWith('bot_') ? 'Configurar Agente' : 'Editar Agente',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(controller: _nameCtrl, style: const TextStyle(fontSize: 13), decoration: _fieldDecoration('Nombre del Bot')),
            const SizedBox(height: 10),
            TextField(controller: _descCtrl, style: const TextStyle(fontSize: 12.5), decoration: _fieldDecoration('Propósito / Objetivo del Bot'), maxLines: 2),
            const SizedBox(height: 10),
            Text('Rol de Operación', style: labelStyle),
            const SizedBox(height: 6),
            DropdownButtonFormField<BotRole>(
              initialValue: _role,
              isDense: true,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurface),
              decoration: _fieldDecoration('Rol'),
              items: [for (final r in BotRole.values) DropdownMenuItem(value: r, child: Text(r.label))],
              onChanged: (val) {
                if (val != null) setState(() => _role = val);
              },
            ),
            const SizedBox(height: 10),
            Text('Canales Habilitados', style: labelStyle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (id, label) in _channelOptions)
                  FilterChip(
                    label: Text(label, style: const TextStyle(fontSize: 11.5)),
                    selected: _channels.contains(id),
                    visualDensity: VisualDensity.compact,
                    onSelected: (on) => setState(() {
                      if (on) {
                        _channels.add(id);
                      } else if (_channels.length > 1) {
                        _channels.remove(id);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Calidez del Tono', style: labelStyle),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ToneWarmth>(
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: ToneWarmth.cercano, label: Text('Cercano')),
                  ButtonSegment(value: ToneWarmth.formal, label: Text('Formal')),
                ],
                selected: {_warmth},
                onSelectionChanged: (set) => setState(() => _warmth = set.first),
              ),
            ),
            const SizedBox(height: 10),
            Text('Habilidades Activas (sincroniza permisos RBAC)', style: labelStyle),
            const SizedBox(height: 6),
            BotSkillsSelector(selectedSkillIds: _skillIds, onChanged: (s) => setState(() => _skillIds = s)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                icon: const Icon(Icons.save_rounded, size: 17),
                label: const Text('Guardar Configuración'),
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: _onSave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
