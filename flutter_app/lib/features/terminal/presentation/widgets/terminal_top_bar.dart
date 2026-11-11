import 'package:flutter/material.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import 'package:go_router/go_router.dart';
import 'terminal_session_item.dart';

/// Barra superior del Terminal con pestañas de sesión, botón de nueva pestaña
/// y menú organizado en español para abrir el Centro de Control Antigravity,
/// alternar el modo de vista y regresar al Centro de Terminales.
class TerminalTopBar extends StatelessWidget {
  final List<TerminalSessionItem> sessions;
  final int activeIndex;
  final bool isSquareMode;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;
  final VoidCallback onAddTab;
  final VoidCallback onToggleSquare;
  final VoidCallback? onOpenAgyPanel;

  const TerminalTopBar({
    super.key,
    required this.sessions,
    required this.activeIndex,
    required this.isSquareMode,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onAddTab,
    required this.onToggleSquare,
    this.onOpenAgyPanel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SizedBox(
        height: 46,
        child: NanoDrawerHeader(
          child: Row(
            children: [
              IconButton(
                tooltip: 'Volver a Terminal',
                onPressed: () {
                  final navigator = Navigator.of(context);
                  if (navigator.canPop()) {
                    navigator.pop();
                  } else {
                    context.go('/terminal');
                  }
                },
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: ListView.builder(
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
                              color: active
                                  ? scheme.primary
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tab.name,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: active
                                        ? scheme.onSurface
                                        : scheme.onSurfaceVariant,
                                    fontWeight: active
                                        ? FontWeight.w600
                                        : FontWeight.w400,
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
                ),
              ),
              IconButton(
                tooltip: 'Nueva pestaña de consola',
                onPressed: onAddTab,
                icon: const Icon(Icons.add_rounded),
              ),
              PopupMenuButton<String>(
                tooltip: 'Menú de vista y sesiones',
                onSelected: (value) {
                  switch (value) {
                    case 'agy_panel':
                      onOpenAgyPanel?.call();
                    case 'new_tab':
                      onAddTab();
                    case 'shape':
                      onToggleSquare();
                    case 'center':
                      context.go('/terminal');
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'agy_panel',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.smart_toy_rounded),
                      title: Text('Centro de Control Antigravity'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'new_tab',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_box_outlined),
                      title: Text('Nueva pestaña de consola'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'shape',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.aspect_ratio_rounded),
                      title: Text(
                        isSquareMode ? 'Expandir pantalla' : 'Vista cuadrada',
                      ),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'center',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.grid_view_rounded),
                      title: Text('Volver al Centro de Terminales'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
