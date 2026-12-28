// QUÉ: Visor de pestañas en carrusel animado estilo CoverFlow / iOS Safari.
// CÓMO: PageView con escala suave y tarjetas que exponen preview, cabecera y cierre [X].
// POR QUÉ: Permite alternar y elegir pestañas de forma visual sin cabeceras duplicadas (< 190 líneas).

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_3d_carousel_page.dart';
import 'browser_carousel_card.dart';

class Browser3DCarouselView extends StatefulWidget {
  final List<BrowserTabModel> tabs;
  final String activeTabId;
  final ValueChanged<String> onSelectTab;
  final VoidCallback onOpenFocused;
  final VoidCallback? onAddTab;
  final ValueChanged<String> onCloseTab, onToggleMaximize, onToggleMinimize;
  final Set<String> minimizedWindowIds;
  final String? maximizedWindowId;
  final double currentZoom;
  final bool isDesktopMode, isDarkModeWeb;
  final Key Function(String tabId) instanceKeyForTab;
  final void Function(String tabId, InAppWebViewController ctrl)?
  onControllerCreated;
  final ValueChanged<String>? onNavigate;
  final void Function(String url)? onExternalPrompt;
  final Uint8List? Function(String tabId)? screenshotProvider;
  final Listenable? thumbnailListenable;

  const Browser3DCarouselView({
    super.key,
    required this.tabs,
    required this.activeTabId,
    required this.onSelectTab,
    required this.onOpenFocused,
    this.onAddTab,
    required this.onCloseTab,
    required this.onToggleMaximize,
    required this.onToggleMinimize,
    required this.minimizedWindowIds,
    this.maximizedWindowId,
    required this.instanceKeyForTab,
    this.screenshotProvider,
    this.thumbnailListenable,
    this.currentZoom = 1.0,
    this.isDesktopMode = false,
    this.isDarkModeWeb = false,
    this.onControllerCreated,
    this.onNavigate,
    this.onExternalPrompt,
  });

  @override
  State<Browser3DCarouselView> createState() => _Browser3DCarouselViewState();
}

class _Browser3DCarouselViewState extends State<Browser3DCarouselView> {
  static final _noThumbnails = ValueNotifier<int>(0);
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isZoomed = false;
  Timer? _selectDebounce;

  @override
  void initState() {
    super.initState();
    final idx = widget.tabs.indexWhere((t) => t.id == widget.activeTabId);
    _currentPage = idx >= 0 ? idx : 0;
    _pageController = PageController(
      initialPage: _currentPage,
      viewportFraction: 0.84,
    );
  }

  void _goTo(int idx) => _pageController.animateToPage(
    idx, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(covariant Browser3DCarouselView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabs.isEmpty) { _currentPage = 0; return; }
    final clamped = _currentPage.clamp(0, widget.tabs.length - 1);
    if (clamped != _currentPage) {
      _currentPage = clamped;
      if (_pageController.hasClients) _pageController.jumpToPage(clamped);
    }
    if (widget.activeTabId != oldWidget.activeTabId) {
      final idx = widget.tabs.indexWhere((t) => t.id == widget.activeTabId);
      if (idx >= 0 && idx != _currentPage && _pageController.hasClients) {
        _currentPage = idx;
        _goTo(idx);
      }
    }
  }

  @override
  void dispose() {
    _selectDebounce?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final isCompactLand =
        MediaQuery.orientationOf(context) == Orientation.landscape &&
        size.height < 540;

    if (widget.tabs.isEmpty) {
      return Center(child: Text('No hay pestañas abiertas', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: const PageStorageKey<String>('browser-3d-carousel'),
            controller: _pageController,
            physics: _isZoomed
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            itemCount: widget.tabs.length,
            onPageChanged: (idx) {
              setState(() {
                _currentPage = idx;
                _isZoomed = false;
              });
              HapticFeedback.selectionClick();
              _selectDebounce?.cancel();
              final tabId = widget.tabs[idx].id;
              _selectDebounce = Timer(const Duration(milliseconds: 140), () {
                if (mounted) widget.onSelectTab(tabId);
              });
            },
            itemBuilder: (context, index) {
              final tab = widget.tabs[index];
              final isCurrent = index == _currentPage;

              return Browser3DCarouselPage(
                controller: _pageController,
                index: index,
                currentPage: _currentPage,
                dismissKey: (!_isZoomed && widget.tabs.length > 1)
                    ? ValueKey('carousel-dismiss-${tab.id}')
                    : null,
                onDismiss: () {
                  HapticFeedback.mediumImpact();
                  widget.onCloseTab(tab.id);
                },
                onActivate: () => _goTo(index),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isCompactLand ? 6 : 8, vertical: isCompactLand ? 4 : 22),
                  child: ListenableBuilder(
                    listenable: widget.thumbnailListenable ?? _noThumbnails,
                    builder: (context, _) => BrowserCarouselCard(
                      tab: tab,
                      isCurrent: isCurrent,
                      previewImage: widget.screenshotProvider?.call(tab.id),
                      onSelect: () {
                        if (isCurrent) {
                          _selectDebounce?.cancel();
                          widget.onSelectTab(tab.id);
                          widget.onOpenFocused();
                        } else {
                          _goTo(index);
                        }
                      },
                      onClose: () => widget.onCloseTab(tab.id),
                      onZoomChanged: isCurrent
                          ? (z) { if (_isZoomed != z) setState(() => _isZoomed = z); }
                          : null,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Browser3DCarouselDots(
          count: widget.tabs.length,
          currentPage: _currentPage,
          isDark: isDark,
          isLandscape: isCompactLand,
          onAddTab: widget.onAddTab == null ? null : () { HapticFeedback.lightImpact(); widget.onAddTab!(); widget.onOpenFocused(); },
          onDone: widget.onOpenFocused,
        ),
        // Reserva altura para que los puntos del carrusel no queden bajo el dock flotante.
        SizedBox(height: isCompactLand ? 58 : 82),
      ],
    );
  }
}
