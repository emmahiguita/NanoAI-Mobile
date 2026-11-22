import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

/// Pestañas compartidas de los perfiles con desplazamiento de borde a borde M3.
/// Usa `padding` interno del `TabBar` para evitar recortar texto al desplazar.
class NanoAgentTabs extends StatelessWidget {
  const NanoAgentTabs({super.key, required this.labels});
  final List<String> labels;

  /// Conserva DefaultTabController y permite desplazar etiquetas sin recortarlas.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      labelColor: visual.text,
      unselectedLabelColor: visual.textMuted,
      indicatorColor: visual.accent,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: visual.line,
      dividerHeight: 1,
      labelStyle: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelStyle: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500),
      labelPadding: const EdgeInsets.symmetric(horizontal: 14),
      tabs: [for (final label in labels) Tab(text: label)],
    );
  }
}
