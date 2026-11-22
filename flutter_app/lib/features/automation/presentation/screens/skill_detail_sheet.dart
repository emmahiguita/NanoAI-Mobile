import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/skills/prompt_skill.dart';

/// Diálogo/hoja para inspeccionar, copiar o editar una skill de instrucciones.
Future<PromptSkill?> showSkillDetailSheet({
  required BuildContext context,
  required PromptSkill skill,
}) {
  return showModalBottomSheet<PromptSkill>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _SkillDetailEditor(skill: skill),
  );
}

class _SkillDetailEditor extends StatefulWidget {
  const _SkillDetailEditor({required this.skill});

  final PromptSkill skill;

  @override
  State<_SkillDetailEditor> createState() => _SkillDetailEditorState();
}

class _SkillDetailEditorState extends State<_SkillDetailEditor> {
  late final TextEditingController _descCtrl;
  late final TextEditingController _instCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.skill.description);
    _instCtrl = TextEditingController(text: widget.skill.instructions);
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _instCtrl.dispose();
    super.dispose();
  }

  String _asMarkdown() =>
      '---\nname: ${widget.skill.name}\ndescription: ${_descCtrl.text.trim()}\n---\n\n${_instCtrl.text.trim()}\n';

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.skill.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar SKILL.md',
                  icon: const Icon(Icons.copy_rounded, size: 20),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _asMarkdown()));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('SKILL.md copiado.')),
                      );
                    }
                  },
                ),
              ],
            ),
            Text(
              'Origen: ${widget.skill.source}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _instCtrl,
              minLines: 6,
              maxLines: 14,
              decoration: const InputDecoration(
                labelText: 'Instrucciones (Markdown)',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final desc = _descCtrl.text.trim();
                    final inst = _instCtrl.text.trim();
                    if (desc.isEmpty || inst.isEmpty) return;
                    Navigator.pop(
                      context,
                      widget.skill.copyWith(description: desc, instructions: inst),
                    );
                  },
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
