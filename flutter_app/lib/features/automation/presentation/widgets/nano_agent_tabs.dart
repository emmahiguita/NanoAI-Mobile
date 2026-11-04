import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

/// Pestanas compartidas de los perfiles: mismo tamano y sin doble contenedor.
class NanoAgentTabs extends StatelessWidget {
  const NanoAgentTabs({super.key, required this.labels});
  final List<String> labels;

  /// Conserva DefaultTabController y permite desplazar etiquetas sin recortarlas.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: visual.text,
        unselectedLabelColor: visual.textMuted,
        indicatorColor: visual.text,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        labelPadding: const EdgeInsets.symmetric(horizontal: 12),
        tabs: [for (final label in labels) Tab(text: label)],
      ),
    );
  }
}
