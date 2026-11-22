// QUÉ HACE: Renderiza el selector compacto de pestaña para cada panel de la vista dividida.
// CÓMO: Muestra el título o host de la pestaña asignada y resalta el panel con foco activo.
// POR QUÉ EXISTE: Desacopla el widget visual del chip selector (SRP) y mantiene BrowserDualSplitView bajo 200 líneas.

import 'package:flutter/material.dart';
import '../../domain/browser_tab_model.dart';

class BrowserSplitPaneChip extends StatelessWidget {
  final BrowserTabModel tab;
  final bool active;
  final ValueChanged<BuildContext> onTap;

  const BrowserSplitPaneChip({
    super.key,
    required this.tab,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final label = tab.title.isNotEmpty
        ? tab.title
        : (Uri.tryParse(tab.url)?.host ?? tab.url);
    return Builder(
      builder: (btnCtx) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onTap(btnCtx),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: active
                ? cs.primaryContainer.withValues(alpha: 0.7)
                : cs.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: active ? 0.65 : 0.38),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const Icon(Icons.arrow_drop_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
