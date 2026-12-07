// browser_dual_split_toolbar.dart — Barra superior de la vista dividida multi-pestaña.
// QUÉ HACE: Renderiza los chips seleccionables de cada panel visible, el botón para añadir
//   paneles, la acción de mosaico rápido, el selector de modo de vista y las opciones de pestaña.
// CÓMO FUNCIONA: Componente stateless reutilizado por [BrowserDualSplitView] que delega
//   todas las mutaciones de slots al controlador padre mediante callbacks explícitos.
// POR QUÉ EXISTE: Separa la presentación de la barra superior de la lógica de slots (SRP, < 100 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/browser_tab_model.dart';
import 'browser_display_mode.dart';
import 'browser_floating_panel.dart';
import 'browser_icon_button.dart';
import 'browser_options_button.dart';
import 'browser_split_pane_chip.dart';
import 'browser_view_mode_button.dart';

/// Resuelve los paneles activos válidos a partir de los IDs fijados y el límite de pantalla.
List<BrowserTabModel> resolveDualSplitPanes({
  required List<String> paneTabIds,
  required List<BrowserTabModel> tabs,
  required BrowserTabModel activeTab,
  required int maxPanes,
}) {
  final byId = {for (final t in tabs) t.id: t};
  final valid = <BrowserTabModel>[];
  for (final id in paneTabIds) {
    final tab = byId[id];
    if (tab != null && !valid.any((v) => v.id == tab.id)) valid.add(tab);
  }
  if (valid.isEmpty && tabs.isNotEmpty) valid.add(activeTab);
  if (valid.length < 2 && tabs.length >= 2) {
    valid.add(tabs.firstWhere((t) => t.id != valid.first.id));
  }
  return valid.take(maxPanes).toList(growable: false);
}

/// Aplica el cambio o eliminación de un slot sobre una nueva lista de IDs de paneles.
({List<String> nextIds, String? nextFocus}) applyDualSplitSlotChoice({
  required List<BrowserTabModel> livePanes,
  required int slot,
  required String choice,
  required String? currentFocus,
}) {
  final ids = livePanes.map((p) => p.id).toList();
  if (choice == '__remove__') {
    ids.removeAt(slot);
    return (nextIds: ids, nextFocus: currentFocus);
  }
  final otherIdx = ids.indexOf(choice);
  if (otherIdx >= 0 && otherIdx != slot) ids[otherIdx] = livePanes[slot].id;
  ids[slot] = choice;
  return (nextIds: ids, nextFocus: choice);
}

/// Muestra el menú contextual de selección o cierre de un panel en vista dividida.
Future<String?> showDualSplitSlotMenu({
  required BuildContext anchor,
  required int slot,
  required List<BrowserTabModel> allTabs,
  required List<BrowserTabModel> panes,
}) {
  final current = panes[slot];
  return showBrowserActionMenu<String>(
    anchor: anchor,
    label: 'Panel ${slot + 1}',
    selected: current.id,
    items: [
      for (final t in allTabs)
        (
          value: t.id,
          title: t.title.isNotEmpty ? t.title : t.url,
          icon: panes.any((p) => p.id == t.id)
              ? CupertinoIcons.arrow_left_right
              : CupertinoIcons.globe,
          enabled: true,
        ),
      if (panes.length > 1)
        (
          value: '__remove__',
          title: 'Quitar panel ${slot + 1}',
          icon: CupertinoIcons.xmark,
          enabled: true,
        ),
    ],
  );
}

/// Barra de herramientas compacta para controlar los paneles de [BrowserDualSplitView].
class BrowserDualSplitToolbar extends StatelessWidget {
  final List<BrowserTabModel> panes;
  final BrowserTabModel focused;
  final int totalTabCount;
  final int maxPanes;
  final VoidCallback? onExit;
  final void Function(BuildContext anchor, int slot) onPickSlot;
  final VoidCallback onAddPane;
  final VoidCallback onTileAll;
  final ValueChanged<BrowserDisplayMode> onDisplayMode;
  final void Function(BuildContext anchor) onOpenOptions;

  const BrowserDualSplitToolbar({
    super.key,
    required this.panes,
    required this.focused,
    required this.totalTabCount,
    required this.maxPanes,
    required this.onPickSlot,
    required this.onAddPane,
    required this.onTileAll,
    required this.onDisplayMode,
    required this.onOpenOptions,
    this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          if (onExit != null)
            BrowserIconButton(
              icon: Icons.arrow_back_rounded,
              label: 'Salir',
              onPressed: onExit,
            ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              itemCount: panes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (_, i) => SizedBox(
                width: 150,
                child: BrowserSplitPaneChip(
                  tab: panes[i],
                  active: focused.id == panes[i].id,
                  onTap: (ctx) => onPickSlot(ctx, i),
                ),
              ),
            ),
          ),
          if (panes.length < maxPanes)
            BrowserIconButton(
              icon: Icons.add_box_outlined,
              label: 'Añadir panel (${panes.length}/$maxPanes)',
              onPressed: onAddPane,
            ),
          if (totalTabCount > panes.length && panes.length < maxPanes)
            BrowserIconButton(
              icon: CupertinoIcons.square_grid_2x2,
              label: 'Mostrar hasta $maxPanes pestañas',
              onPressed: onTileAll,
            ),
          BrowserViewModeButton(
            mode: BrowserDisplayMode.splitView,
            tabCount: totalTabCount,
            onSelected: onDisplayMode,
          ),
          BrowserOptionsButton(onOpen: onOpenOptions),
        ],
      ),
    );
  }
}
