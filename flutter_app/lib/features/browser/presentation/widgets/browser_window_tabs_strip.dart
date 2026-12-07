// QUÉ: Tira horizontal de pestañas estilo iOS Safari para Nano Browser.
// CÓMO: Coordina lista desplazable de BrowserWindowTabPill y botón de creación de pestañas.
// POR QUÉ: Permite alternar y cerrar pestañas con ergonomía y adaptación compacta en apaisado.

import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_tab_drag_reorder.dart';
import 'browser_window_tab_pill.dart';

part 'browser_window_tabs_strip_add_button.part.dart';

class BrowserWindowTabsStrip extends StatefulWidget {
  final List<BrowserTabModel> tabs;
  final String activeTabId;
  final ValueChanged<String> onSelectTab, onCloseTab;
  final void Function(int oldIndex, int newIndex) onReorderTabs;
  final VoidCallback onAddTab;

  const BrowserWindowTabsStrip({
    super.key,
    required this.tabs,
    required this.activeTabId,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onReorderTabs,
    required this.onAddTab,
  });

  @override
  State<BrowserWindowTabsStrip> createState() => _BrowserWindowTabsStripState();
}

class _BrowserWindowTabsStripState extends State<BrowserWindowTabsStrip> {
  final _scroll = ScrollController();
  (String, int, double, double)? _revealRequest;

  /// Revela la cápsula activa al cambiar la selección o el espacio disponible.
  /// Deja libre el desplazamiento manual mientras se mantiene esa selección.
  void _revealActive(double viewport, double extent, bool reduceMotion) {
    final index = widget.tabs.indexWhere((tab) => tab.id == widget.activeTabId);
    if (index < 0 || viewport <= 0) return;
    final request = (widget.activeTabId, index, viewport, extent);
    if (_revealRequest == request) return;
    _revealRequest = request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _revealRequest != request) return;
      final position = _scroll.position;
      if (!position.hasContentDimensions) return;
      final start = index * extent;
      final end = start + extent - 6;
      final firstVisibleOffset = (end - viewport).clamp(0.0, start);
      final target = position.pixels
          .clamp(firstVisibleOffset, start)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if ((target - position.pixels).abs() < 0.5) return;
      if (reduceMotion) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      _revealRequest = null;
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final isCompactLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape &&
        size.height < 540;
    final touchSize = theme.platform == TargetPlatform.iOS ? 38.0 : 40.0;
    final visualHeight = isCompactLandscape ? 26.0 : 32.0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final useBlur = NanoDevicePerformanceTier.instance.allowDockBackdropBlur;
    final bg = isDark
        ? theme.colorScheme.surface.withValues(alpha: useBlur ? 0.62 : 0.96)
        : theme.colorScheme.surfaceContainerHigh.withValues(
            alpha: useBlur ? 0.72 : 0.96,
          );
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.22);

    final stripBody = Container(
      height: touchSize,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: bg),
      foregroundDecoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: border, width: 0.7)),
      ),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final maxCap = isCompactLandscape
                    ? 140.0
                    : (width >= 760 ? 210.0 : 170.0);
                final minCap = isCompactLandscape ? 104.0 : 116.0;
                final ideal = widget.tabs.isEmpty
                    ? maxCap
                    : (width / widget.tabs.length) - 6.0;
                final pillWidth = ideal
                    .clamp(minCap, maxCap)
                    .clamp(0.0, width)
                    .toDouble();
                final extent = pillWidth + 6;
                _revealActive(width, extent, reduceMotion);
                return ListView.builder(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: widget.tabs.length,
                  itemExtent: extent,
                  itemBuilder: (context, index) {
                    final tab = widget.tabs[index];
                    return BrowserTabDragReorder(
                      key: ValueKey(tab.id),
                      index: index,
                      onReorder: widget.onReorderTabs,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: BrowserWindowTabPill(
                          tab: tab,
                          isSelected: tab.id == widget.activeTabId,
                          isDark: isDark,
                          isLandscape: isCompactLandscape,
                          visualHeight: visualHeight,
                          touchSize: touchSize,
                          canClose: widget.tabs.length > 1,
                          onSelectTab: widget.onSelectTab,
                          onCloseTab: widget.onCloseTab,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          _buildBrowserAddButton(
            context: context,
            isDark: isDark,
            isLandscape: isCompactLandscape,
            touchSize: touchSize,
            onAddTab: widget.onAddTab,
          ),
        ],
      ),
    );

    return ClipRect(
      child: useBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: stripBody,
            )
          : stripBody,
    );
  }
}
