// bot_policy_section.dart — Políticas avanzadas, conocimiento RAG, horario y portabilidad JSON del bot.
//
// QUÉ HACE:
// Encapsula los controladores ([BotPolicyControllers]), el selector de canales ([BotChannelsPicker])
// y el panel colapsable ([BotPolicySection]) para editar contactos permitidos/silenciados, modelo
// preferido, horario programado, documentos PDF/Office adjuntos (RAG) y exportar/importar `.json`.
//
// CÓMO FUNCIONA:
// Sincroniza directamente con [BotPolicyHelpers] sobre `BotDefinition.policies` (cero migración
// SQLite) y delega selección de archivos/JSON a [BotKnowledgeAndPortability].
//
// POR QUÉ EXISTE:
// Mantiene `bot_editor_dialog.dart` por debajo del límite estricto de 200 líneas (SRP).
library;

import 'package:flutter/material.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_knowledge_and_portability.dart';
import '../../engine/bot/bot_policy_helpers.dart';

/// Agrupa el ciclo de vida de los campos de políticas, horario y documentos del editor de bots.
final class BotPolicyControllers {
  BotPolicyControllers.fromBot(BotDefinition bot)
    : allowed = TextEditingController(text: bot.allowedContacts.join(', ')),
      muted = TextEditingController(text: bot.mutedContacts.join(', ')),
      model = TextEditingController(text: bot.preferredModelId),
      schedule = TextEditingController(text: bot.scheduleCron),
      documents = List<String>.of(bot.attachedDocumentIds);

  final TextEditingController allowed;
  final TextEditingController muted;
  final TextEditingController model;
  final TextEditingController schedule;
  final List<String> documents;

  /// Aplica los valores editados al [BotDefinition] usando [BotPolicyHelpers.withPolicies].
  BotDefinition applyTo(BotDefinition bot) => bot.withPolicies(
    allowedContacts: _splitCsv(allowed.text),
    mutedContacts: _splitCsv(muted.text),
    preferredModelId: model.text.trim(),
    scheduleCron: schedule.text.trim(),
    attachedDocumentIds: documents,
  );

  void dispose() {
    allowed.dispose(); muted.dispose(); model.dispose(); schedule.dispose();
  }

  static List<String> _splitCsv(String raw) =>
      raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

/// Selector compacto de canales habilitados para [BotEditorDialog].
class BotChannelsPicker extends StatelessWidget {
  const BotChannelsPicker({super.key, required this.selected, required this.onChanged});

  static const _options = [
    ('whatsapp', 'WhatsApp'),
    ('whatsapp_business', 'W. Business'),
    ('telegram', 'Telegram'),
    ('telegram_bot', 'Telegram Bot API'),
    ('app_ui', 'App UI'),
  ];

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (id, label) in _options)
        FilterChip(
          label: Text(label, style: const TextStyle(fontSize: 11.5)),
          selected: selected.contains(id),
          visualDensity: VisualDensity.compact,
          onSelected: (on) {
            final next = Set<String>.of(selected);
            if (on) { next.add(id); } else if (next.length > 1) { next.remove(id); }
            onChanged(next);
          },
        ),
    ],
  );
}

/// Sección colapsable de conocimiento (RAG), horario, contactos, modelo y exportar/importar JSON.
class BotPolicySection extends StatefulWidget {
  const BotPolicySection({
    super.key,
    required this.controllers,
    required this.onExportJson,
    required this.onImportJson,
  });

  final BotPolicyControllers controllers;
  final VoidCallback onExportJson;
  final VoidCallback onImportJson;

  @override
  State<BotPolicySection> createState() => _BotPolicySectionState();
}

class _BotPolicySectionState extends State<BotPolicySection> {
  InputDecoration _dec(String label, String hint) => InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  Future<void> _addDocument() async {
    final path = await BotKnowledgeAndPortability.pickKnowledgeDocument();
    if (path == null || !mounted) return;
    if (!widget.controllers.documents.contains(path)) {
      setState(() => widget.controllers.documents.add(path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controllers;
    final scheme = Theme.of(context).colorScheme;
    final activeCount = [
      c.allowed.text.trim(), c.muted.text.trim(), c.model.text.trim(), c.schedule.text.trim(),
    ].where((v) => v.isNotEmpty).length + (c.documents.isNotEmpty ? 1 : 0);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          dense: true,
          visualDensity: VisualDensity.compact,
          leading: Icon(Icons.tune_rounded, size: 17, color: scheme.onSurfaceVariant),
          title: Text(
            activeCount > 0 ? 'Conocimiento, horario y políticas ($activeCount)' : 'Conocimiento, horario y políticas',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
          ),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.attach_file_rounded, size: 15),
                  label: const Text('Adjuntar PDF/Doc', style: TextStyle(fontSize: 11.5)),
                  visualDensity: VisualDensity.compact,
                  onPressed: _addDocument,
                ),
                for (final doc in c.documents)
                  InputChip(
                    label: Text(doc.split(RegExp(r'[/\\]')).last, style: const TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    onDeleted: () => setState(() => c.documents.remove(doc)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(controller: c.schedule, style: const TextStyle(fontSize: 12), decoration: _dec('Nota de horario (automatizar en Reglas)', 'Referencia: 08:00 diario')),
            const SizedBox(height: 8),
            TextField(controller: c.allowed, style: const TextStyle(fontSize: 12), decoration: _dec('Contactos permitidos (CSV)', 'Ej: Juan, +57300... (vacío = todos)')),
            const SizedBox(height: 8),
            TextField(controller: c.muted, style: const TextStyle(fontSize: 12), decoration: _dec('Contactos silenciados (CSV)', 'Ej: Spam, Grupo pruebas')),
            const SizedBox(height: 8),
            TextField(controller: c.model, style: const TextStyle(fontSize: 12), decoration: _dec('Referencia de modelo (usa el modelo activo)', 'Ej: qwen3-1.7b, gemma-3-1b')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: widget.onExportJson, icon: const Icon(Icons.ios_share_rounded, size: 15), label: const Text('Exportar .json', style: TextStyle(fontSize: 11.5)))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: widget.onImportJson, icon: const Icon(Icons.upload_file_rounded, size: 15), label: const Text('Importar .json', style: TextStyle(fontSize: 11.5)))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
