// browser_devtools_automation_list.dart — Lista visual de nodos indexados `@id` (DOM + Shadow DOM).
// QUÉ HACE: Renderiza los elementos interactivos capturados con acciones rápidas (Resaltar, Hover, Clic).
// CÓMO FUNCIONA: Widget puro sin estado mutable; delega eventos mediante callbacks al panel padre.
// POR QUÉ EXISTE: Aplica SRP y mantiene `browser_devtools_automation_view.dart` < 180 líneas.
library;

import 'package:flutter/material.dart';

class BrowserDevToolsAutomationList extends StatelessWidget {
  const BrowserDevToolsAutomationList({
    super.key,
    required this.nodes,
    required this.onSelect,
    required this.onHighlight,
    required this.onHover,
    required this.onClick,
  });

  final List<Map<String, dynamic>> nodes;
  final ValueChanged<String> onSelect;
  final void Function(String idTag, String rawSelector) onHighlight;
  final ValueChanged<String> onHover;
  final ValueChanged<String> onClick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 150,
      child: ListView.separated(
        itemCount: nodes.length,
        separatorBuilder: (_, __) => Divider(
          height: 1,
          color: scheme.outlineVariant.withValues(alpha: 0.3),
        ),
        itemBuilder: (_, i) {
          final n = nodes[i];
          final idTag = '@${n['id']}';
          final label = '${n['label'] ?? n['text'] ?? n['name'] ?? n['tag'] ?? ''}';
          return ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            leading: Text(
              idTag,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: scheme.primary,
                fontSize: 11,
              ),
            ),
            title: Text(
              '${n['tag']} · $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Wrap(
              spacing: 2,
              children: [
                IconButton(
                  icon: const Icon(Icons.ads_click_rounded, size: 15),
                  tooltip: 'Resaltar',
                  onPressed: () => onHighlight(idTag, '${n['selector'] ?? idTag}'),
                ),
                IconButton(
                  icon: const Icon(Icons.mouse_outlined, size: 15),
                  tooltip: 'Hover',
                  onPressed: () => onHover(idTag),
                ),
                IconButton(
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  tooltip: 'Clic',
                  onPressed: () => onClick(idTag),
                ),
              ],
            ),
            onTap: () => onSelect(idTag),
          );
        },
      ),
    );
  }
}
