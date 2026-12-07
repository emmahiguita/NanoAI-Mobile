// bot_skills_catalog_section.dart — Lista viva de skills operativas reales de Nano.
// QUÉ HACE: Muestra las 10 skills reales de `BotSkillsCatalog` con su estado operativo actual.
// CÓMO FUNCIONA: Reutiliza [resolveNanoMcpSkillsSnapshot] y [NanoSkillLiveTile] sin duplicar lógica.
// POR QUÉ EXISTE: Evita mostrar un catálogo estático ciego sin saber cuáles skills sirven (< 200 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../automation_visual_theme.dart';
import '../widgets/mcp/mcp_skills_status_resolver.dart';
import '../widgets/mcp/mcp_status_rows.dart';

/// Lista viva con las habilidades operativas reales de Nano y su estado actual.
class BotSkillsCatalogSection extends ConsumerWidget {
  const BotSkillsCatalogSection({super.key, required this.visual});

  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = resolveNanoMcpSkillsSnapshot(ref);
    final entries = snapshot.skills;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Skills reales de Nano · ${snapshot.activeSkillsCount}/${entries.length} funcionando',
          style: TextStyle(
            fontFamily: 'Inter',
            color: visual.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final entry in entries)
          NanoSkillLiveTile(entry: entry, visual: visual, showToolsList: true),
      ],
    );
  }
}
