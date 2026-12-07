import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../application/browser_webview_registry.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_site_theme.dart';
import 'browser_window_thumbnail_preview.dart';

/// Cuadrícula profesional de miniaturas para todas las ventanas del navegador.
///
/// QUÉ HACE: muestra todas las pestañas abiertas en una grilla adaptable de
/// miniaturas (2 columnas en móvil, 3+ en pantallas anchas).
/// CÓMO FUNCIONA: renderiza la captura real con [BrowserWindowThumbnailPreview]
/// o su fallback estilizado, destacando la pestaña activa con borde `primary`.
/// POR QUÉ: permite ver y cambiar entre todas las ventanas de un vistazo sin
/// apilar WebViews gigantes ni dejar tarjetas negras cortadas.
class BrowserWindowsThumbnailGrid extends StatelessWidget {
  const BrowserWindowsThumbnailGrid({
    super.key,
    required this.tabs,
    required this.activeTabId,
    required this.registry,
    required this.scrollController,
    required this.onSelectTab,
    required this.onCloseTab,
  });

  final List<BrowserTabModel> tabs;
  final String activeTabId;
  final BrowserWebViewRegistry registry;
  final ScrollController scrollController;
  final ValueChanged<String> onSelectTab;
  final ValueChanged<String> onCloseTab;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
        final cardRatio = width >= 800 ? 1.0 : 0.72;
        final bottomClearance = math.max(96.0, MediaQuery.paddingOf(context).bottom + 24.0);
        return GridView.builder(
          controller: scrollController,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(12, 8, 12, bottomClearance),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: cardRatio,
          ),
          itemCount: tabs.length,
          itemBuilder: (context, index) => _WindowThumbnailCard(
            key: ValueKey('thumb_grid_${tabs[index].id}'),
            tab: tabs[index],
            registry: registry,
            isActive: tabs[index].id == activeTabId,
            onTap: () => onSelectTab(tabs[index].id),
            onClose: () => onCloseTab(tabs[index].id),
          ),
        );
      },
    );
  }
}

class _WindowThumbnailCard extends StatelessWidget {
  const _WindowThumbnailCard({
    super.key,
    required this.tab,
    required this.registry,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  final BrowserTabModel tab;
  final BrowserWebViewRegistry registry;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = tab.title.trim().isNotEmpty ? tab.title.trim() : tab.displayHost;
    final borderColor = scheme.outlineVariant.withValues(
      alpha: isActive ? 0.65 : 0.35,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Column(
          children: [
            _CardTopBar(
              tab: tab,
              title: title,
              isActive: isActive,
              onTap: onTap,
              onClose: onClose,
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: registry.thumbnailRevision,
                builder: (context, _) => BrowserWindowThumbnailPreview(
                  tab: tab,
                  previewImage: registry.screenshotFor(tab.id),
                  onTap: onTap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTopBar extends StatelessWidget {
  const _CardTopBar({
    required this.tab,
    required this.title,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  final BrowserTabModel tab;
  final String title;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: isActive
          ? scheme.primaryContainer.withValues(alpha: 0.45)
          : scheme.surfaceContainer,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          child: Row(
            children: [
              BrowserSiteTheme.buildFavicon(tab.url, size: 15),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar pestaña',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                padding: EdgeInsets.zero,
                onPressed: onClose,
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
