import 'package:flutter/material.dart';

import '../../../../core/widgets/nano_top_bar.dart';
import 'terminal_session_item.dart';

/// Barra superior de la consola de desarrollo sobre NanoTopBar universal.
///
/// Aloja las pestañas de sesión PTY activas y el botón de nueva pestaña,
/// evitando menús de 3 puntos duplicados.
class TerminalTopBar extends StatelessWidget {
  final List<TerminalSessionItem> sessions;
  final int activeIndex;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;
  final VoidCallback onAddTab;
  final VoidCallback? onOpenAgyControl;
  /// Reduce la altura vertical (38dp vs 48dp) en modo horizontal o pantallas compactas.
  final bool compact;

  const TerminalTopBar({
    super.key,
    required this.sessions,
    required this.activeIndex,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onAddTab,
    this.onOpenAgyControl,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SizedBox(
        height: compact ? 38 : 48,
        child: NanoTopBar(
          showBack: true,
          fallbackRoute: '/terminal',
          padding: const EdgeInsets.symmetric(horizontal: 4),
          center: _SessionTabsStrip(
            sessions: sessions,
            activeIndex: activeIndex,
            onSelectTab: onSelectTab,
            onCloseTab: onCloseTab,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onOpenAgyControl != null)
                IconButton(
                  tooltip: 'Centro Antigravity CLI',
                  onPressed: onOpenAgyControl,
                  icon: const Icon(Icons.tune_rounded, size: 20),
                ),
              IconButton(
                tooltip: 'Nueva pestaña de consola',
                onPressed: onAddTab,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tira horizontal de pestañas activas de consola.
class _SessionTabsStrip extends StatelessWidget {
  const _SessionTabsStrip({
    required this.sessions,
    required this.activeIndex,
    required this.onSelectTab,
    required this.onCloseTab,
  });

  final List<TerminalSessionItem> sessions;
  final int activeIndex;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final tab = sessions[index];
        final active = index == activeIndex;
        return InkWell(
          onTap: () => onSelectTab(index),
          child: Container(
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: active ? scheme.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tab.name,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: active ? scheme.onSurface : scheme.onSurfaceVariant,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (sessions.length > 1)
                  IconButton(
                    tooltip: 'Cerrar ${tab.name}',
                    onPressed: () => onCloseTab(tab.id),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}
