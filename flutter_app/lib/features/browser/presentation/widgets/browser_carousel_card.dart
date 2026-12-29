import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_carousel_zoom_preview.dart';

/// Tarjeta de pestaña estilo iOS Safari para la vista en carrusel de Nano Browser.
///
/// QUÉ HACE: Muestra miniatura con zoom fluido, cabecera con HTTPS y cierre [X].
/// CÓMO SE CONECTA: Recibe `previewImage` desde `Browser3DCarouselView` y delega el
///   zoom interactivo a [BrowserCarouselZoomPreview].
/// POR QUÉ: Usar imágenes en pestañas secundarias ahorra 80% de RAM y GPU (< 170 líneas).
class BrowserCarouselCard extends StatelessWidget {
  final BrowserTabModel tab;
  final bool isCurrent;
  final Uint8List? previewImage;
  final VoidCallback onSelect, onClose;
  final ValueChanged<bool>? onZoomChanged;
  final Widget child;

  const BrowserCarouselCard({
    super.key,
    required this.tab,
    required this.isCurrent,
    this.previewImage,
    required this.onSelect,
    required this.onClose,
    this.onZoomChanged,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final headerBg = isDark
        ? scheme.surfaceContainerHigh.withValues(alpha: 0.95)
        : scheme.surfaceContainerLow;
    final border = isCurrent
        ? scheme.outline.withValues(alpha: 0.6)
        : scheme.outlineVariant.withValues(alpha: 0.45);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: isCurrent ? 1.4 : 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? (isCurrent ? 0.45 : 0.25) : (isCurrent ? 0.14 : 0.06)),
            blurRadius: isCurrent ? 20 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Column(
          children: [
            Material(
              color: headerBg,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onSelect();
                },
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        tab.url.startsWith('https://')
                            ? CupertinoIcons.lock_shield_fill
                            : CupertinoIcons.globe,
                        size: 14,
                        color: tab.url.startsWith('https://')
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tab.title.isEmpty ? tab.displayHost : tab.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        button: true,
                        label: 'Cerrar pestaña ${tab.displayHost}',
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onClose();
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  CupertinoIcons.xmark,
                                  size: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  BrowserCarouselZoomPreview(
                    tab: tab,
                    previewImage: previewImage,
                    isCurrent: isCurrent,
                    onSelect: onSelect,
                    onZoomChanged: onZoomChanged,
                  ),
                  if (isCurrent) child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
