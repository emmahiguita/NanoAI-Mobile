// browser_dual_split_view.dart — Vista dividida universal multi-pestaña (2 hasta N en paralelo).
// QUÉ HACE: Permite mostrar simultáneamente desde 2 hasta el máximo funcional de pestañas web
//   vivas en la misma pantalla (columnas/cuadrícula 2D) con foco independiente y selector por celda.
// CÓMO FUNCIONA: Mantiene `_paneTabIds`, delega la barra superior a [BrowserDualSplitToolbar],
//   el layout 2D a [BrowserMultiSplitGrid] y conserva los WebViews intactos con `instanceKeyForTab`.
// POR QUÉ EXISTE: Escala la vista dividida a pantalla completa en escritorio, tablet y móvil (< 199 líneas).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_display_mode.dart';
import 'browser_dual_split_toolbar.dart';
import 'browser_find_in_page_widget.dart';
import 'browser_multi_split_grid.dart';
import 'browser_stack_page_factory.dart';

class BrowserDualSplitView extends StatefulWidget {
  final BrowserTabState tabState;
  final bool isEmbedded, isDesktopMode, isDarkModeWeb, showFindInPage;
  final WidgetRef ref;
  final Key Function(String tabId) instanceKeyForTab;
  final VoidCallback onAddTab, onCloseFindInPage;
  final VoidCallback? onExit;
  final ValueChanged<BrowserDisplayMode> onDisplayMode;
  final void Function(BrowserTabModel, BuildContext) onOpenOptions;
  final void Function(String id) onToggleMinimize, onToggleMaximize, onCloseTab;
  final void Function(String tabId, String url) onNavigate;

  const BrowserDualSplitView({
    super.key,
    required this.tabState,
    required this.isEmbedded,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.showFindInPage,
    required this.ref,
    required this.instanceKeyForTab,
    required this.onAddTab,
    required this.onCloseFindInPage,
    required this.onDisplayMode,
    required this.onOpenOptions,
    required this.onToggleMinimize,
    required this.onToggleMaximize,
    required this.onCloseTab,
    required this.onNavigate,
    this.onExit,
  });

  @override
  State<BrowserDualSplitView> createState() => _BrowserDualSplitViewState();
}

class _BrowserDualSplitViewState extends State<BrowserDualSplitView> {
  final List<String> _paneTabIds = [];
  String? _focusedTabId;

  List<BrowserTabModel> _resolvePanes(List<BrowserTabModel> tabs, int maxPanes) =>
      resolveDualSplitPanes(
        paneTabIds: _paneTabIds,
        tabs: tabs,
        activeTab: widget.tabState.activeTab,
        maxPanes: maxPanes,
      );

  void _commitPanes(List<String> ids, String? focus, {String? resumeId}) {
    setState(() {
      _paneTabIds..clear()..addAll(ids);
      _focusedTabId = focus;
    });
    if (resumeId != null) {
      widget.ref.read(browserWebViewRegistryProvider).resumeTab(resumeId);
    }
  }

  Future<void> _pickTabForSlot(
    BuildContext anchor,
    int slot,
    List<BrowserTabModel> panes,
    int maxPanes,
  ) async {
    if (slot < 0 || slot >= panes.length) return;
    final choice = await showDualSplitSlotMenu(
      anchor: anchor, slot: slot, allTabs: widget.tabState.tabs, panes: panes,
    );
    if (!mounted || choice == null) return;
    final livePanes = _resolvePanes(widget.tabState.tabs, maxPanes);
    if (slot >= livePanes.length) return;
    final updated = applyDualSplitSlotChoice(
      livePanes: livePanes, slot: slot, choice: choice, currentFocus: _focusedTabId,
    );
    _commitPanes(
      updated.nextIds,
      updated.nextFocus,
      resumeId: choice == '__remove__' ? null : choice,
    );
  }

  void _addPane(List<BrowserTabModel> panes, int maxPanes) {
    if (panes.length >= maxPanes) return;
    final unused = widget.tabState.tabs.where((t) => !panes.any((p) => p.id == t.id)).toList();
    if (unused.isNotEmpty) {
      final next = unused.first;
      _commitPanes([...panes.map((p) => p.id), next.id], next.id, resumeId: next.id);
      return;
    }
    widget.onAddTab();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final livePanes = _resolvePanes(widget.tabState.tabs, maxPanes);
      final newest = widget.tabState.tabs.lastOrNull;
      if (newest == null || livePanes.length >= maxPanes || livePanes.any((p) => p.id == newest.id)) {
        return;
      }
      _commitPanes([...livePanes.map((p) => p.id), newest.id], newest.id, resumeId: newest.id);
    });
  }

  void _tileAll(int maxPanes) {
    final all = widget.tabState.tabs.take(maxPanes).map((t) => t.id).toList();
    _commitPanes(all, all.isNotEmpty ? all.first : _focusedTabId);
    final reg = widget.ref.read(browserWebViewRegistryProvider);
    for (final id in all) {
      reg.resumeTab(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxPanes = BrowserMultiSplitGrid.maxFunctionalPanes(
          Size(constraints.maxWidth, (constraints.maxHeight - 48).clamp(220, 4000)),
        );
        final reg = widget.ref.read(browserWebViewRegistryProvider);
        final tabs = widget.tabState.tabs;
        final panes = _resolvePanes(tabs, maxPanes);
        if (panes.isEmpty) return const SizedBox.shrink();
        final focused = panes.firstWhere((p) => p.id == _focusedTabId, orElse: () => panes.first);
        final pages = BrowserStackPageFactory(
          tabState: widget.tabState,
          minimizedWindowIds: const {},
          maximizedWindowId: null,
          isDesktopMode: widget.isDesktopMode,
          isDarkModeWeb: widget.isDarkModeWeb,
          ref: widget.ref,
          instanceKeyForTab: widget.instanceKeyForTab,
          onToggleMinimize: widget.onToggleMinimize,
          onToggleMaximize: (id) {
            widget.ref.read(browserTabProvider.notifier).selectTab(id);
            widget.onDisplayMode(BrowserDisplayMode.focused);
          },
          onCloseTab: widget.onCloseTab,
          onNavigate: widget.onNavigate,
        );
        final toolbar = BrowserDualSplitToolbar(
          panes: panes,
          focused: focused,
          totalTabCount: tabs.length,
          maxPanes: maxPanes,
          onExit: widget.onExit,
          onPickSlot: (ctx, slot) => _pickTabForSlot(ctx, slot, panes, maxPanes),
          onAddPane: () => _addPane(panes, maxPanes),
          onTileAll: () => _tileAll(maxPanes),
          onDisplayMode: widget.onDisplayMode,
          onOpenOptions: (ctx) {
            widget.ref.read(browserTabProvider.notifier).selectTab(focused.id);
            widget.onOpenOptions(focused, ctx);
          },
        );
        return NanoViewportColumn(
          header: Column(
            children: [
              widget.isEmbedded ? toolbar : NanoDrawerHeader(child: toolbar),
              if (widget.showFindInPage)
                BrowserFindInPageWidget(
                  controller: reg.controllerFor(focused.id),
                  onClose: widget.onCloseFindInPage,
                ),
            ],
          ),
          body: BrowserMultiSplitGrid(
            panes: panes,
            focusedTabId: focused.id,
            onFocusTab: (id) {
              if (_focusedTabId != id) setState(() => _focusedTabId = id);
              widget.ref.read(browserTabProvider.notifier).selectTab(id);
            },
            paneBuilder: (tab, active) => pages.pane(context, tab, isActive: active),
          ),
        );
      },
    );
  }
}
