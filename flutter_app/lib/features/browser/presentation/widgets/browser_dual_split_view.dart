// QUÉ HACE: Vista dividida profesional con dos pestañas simultáneas seleccionables, intercambio rápido (↔) y foco independiente.
// CÓMO FUNCIONA: Mantiene _leftTabId, _rightTabId y _focusedTabId; usa BrowserStackPageFactory y BrowserResizableSplit.
// POR QUÉ EXISTE: Permite usar dos webs en paralelo como en escritorio/web tanto en teléfono (vertical/horizontal) como en tablet.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_display_mode.dart';
import 'browser_floating_panel.dart';
import 'browser_find_in_page_widget.dart';
import 'browser_icon_button.dart';
import 'browser_options_button.dart';
import 'browser_resizable_split.dart';
import 'browser_split_pane_chip.dart';
import 'browser_stack_page_factory.dart';
import 'browser_view_mode_button.dart';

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
  String? _leftTabId;
  String? _rightTabId;
  String? _focusedTabId;

  (BrowserTabModel, BrowserTabModel) _resolvePair(List<BrowserTabModel> tabs) {
    final active = widget.tabState.activeTab;
    final left = tabs.firstWhere((t) => t.id == _leftTabId, orElse: () => active);
    final right = tabs.firstWhere(
      (t) => t.id == _rightTabId && t.id != left.id,
      orElse: () => tabs.firstWhere((t) => t.id != left.id, orElse: () => left),
    );
    return (left, right);
  }

  Future<void> _pickTab(BuildContext anchor, bool isLeft, BrowserTabModel current, BrowserTabModel other) async {
    final tabs = widget.tabState.tabs;
    final choice = await showBrowserActionMenu<String>(
      anchor: anchor,
      label: isLeft ? 'Panel principal' : 'Panel secundario',
      selected: current.id,
      items: [
        for (final t in tabs)
          (
            value: t.id,
            title: t.title.isNotEmpty ? t.title : t.url,
            icon: t.id == other.id ? CupertinoIcons.arrow_left_right : CupertinoIcons.globe,
            enabled: true,
          ),
      ],
    );
    if (!mounted || choice == null) return;
    setState(() {
      if (isLeft) {
        if (choice == other.id) _rightTabId = current.id;
        _leftTabId = choice;
      } else {
        if (choice == other.id) _leftTabId = current.id;
        _rightTabId = choice;
      }
      _focusedTabId = choice;
    });
    widget.ref.read(browserWebViewRegistryProvider).resumeTab(choice);
  }

  @override
  Widget build(BuildContext context) {
    final reg = widget.ref.read(browserWebViewRegistryProvider);
    final tabs = widget.tabState.tabs;
    final (left, right) = _resolvePair(tabs);
    final focused = _focusedTabId == right.id ? right : left;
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

    final toolbar = Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          if (widget.onExit != null)
            BrowserIconButton(icon: Icons.arrow_back_rounded, label: 'Salir', onPressed: widget.onExit),
          Expanded(child: BrowserSplitPaneChip(tab: left, active: focused.id == left.id, onTap: (ctx) => _pickTab(ctx, true, left, right))),
          BrowserIconButton(
            icon: CupertinoIcons.arrow_left_right,
            label: 'Intercambiar paneles',
            onPressed: () => setState(() {
              _leftTabId = right.id;
              _rightTabId = left.id;
            }),
          ),
          Expanded(child: BrowserSplitPaneChip(tab: right, active: focused.id == right.id, onTap: (ctx) => _pickTab(ctx, false, right, left))),
          BrowserIconButton(icon: Icons.add_rounded, label: 'Nueva pestaña', onPressed: widget.onAddTab),
          BrowserViewModeButton(mode: BrowserDisplayMode.splitView, tabCount: tabs.length, onSelected: widget.onDisplayMode),
          BrowserOptionsButton(onOpen: (ctx) => widget.onOpenOptions(focused, ctx)),
        ],
      ),
    );

    final headerBar = widget.isEmbedded ? toolbar : NanoDrawerHeader(child: toolbar);
    return NanoViewportColumn(
      header: Column(
        children: [
          headerBar,
          if (widget.showFindInPage)
            BrowserFindInPageWidget(controller: reg.controllerFor(focused.id), onClose: widget.onCloseFindInPage),
        ],
      ),
      body: left.id == right.id
          ? pages.pane(context, left, isActive: true)
          : BrowserResizableSplit(
              left: Listener(
                onPointerDown: (_) => setState(() => _focusedTabId = left.id),
                child: pages.pane(context, left, isActive: focused.id == left.id),
              ),
              right: Listener(
                onPointerDown: (_) => setState(() => _focusedTabId = right.id),
                child: pages.pane(context, right, isActive: focused.id == right.id),
              ),
            ),
    );
  }
}
