import 'package:flutter/material.dart';

import '../../application/bot/bot_skills_catalog.dart';
import '../automation_visual_theme.dart';

/// Lista de solo lectura con las habilidades operativas del catálogo de bots.
class BotSkillsCatalogSection extends StatelessWidget {
  const BotSkillsCatalogSection({super.key, required this.visual});

  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context) {
    const skills = BotSkillsCatalog.allSkills;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Skills operativas de Bots (${skills.length})',
          style: TextStyle(
            fontFamily: 'Inter',
            color: visual.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final botSkill in skills)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(botSkill.icon, size: 19, color: visual.accent),
            title: Text(
              botSkill.name,
              style: TextStyle(
                color: visual.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${botSkill.category} · ${botSkill.toolNames.join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: visual.textMuted, fontSize: 11),
            ),
          ),
      ],
    );
  }
}
