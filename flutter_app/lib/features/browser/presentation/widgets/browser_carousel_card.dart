import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_site_theme.dart';

/// Tarjeta de pestaña estilo iOS Safari para la vista en carrusel de Nano Browser.
///
/// QUÉ HACE: Muestra miniatura (screenshot) o vista web viva, cabecera con HTTPS y cierre [X].
/// CÓMO SE CONECTA: Recibe `previewImage` desde `Browser3DCarouselView` y activa pestaña al tap.
/// POR QUÉ: Usar imágenes en pestañas secundarias ahorra 80% de RAM y GPU (< 180 líneas).
class BrowserCarouselCard extends StatelessWidget {
  final BrowserTabModel tab;
  final bool isCurrent;
  final Uint8List? previewImage;
  final VoidCallback onSelect, onClose;
  final Widget child;

  const BrowserCarouselCard({
    super.key,
    required this.tab,
    required this.isCurrent,
    this.previewImage,
    required this.onSelect,
    required this.onClose,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final headerBg = isDark
        ? theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.95)
        : const Color(0xFFF8FAFC);
    final border = isCurrent
        ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF007AFF))
        : (isDark ? Colors.white12 : Colors.black12);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: isCurrent ? 2.0 : 1.0),
        boxShadow: [
          BoxShadow(
            color: isCurrent
                ? (isDark ? const Color(0x3838BDF8) : const Color(0x26007AFF))
                : Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: isCurrent ? 24 : 12,
            offset: const Offset(0, 6),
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
                        color: isDark ? Colors.white10 : Colors.black12,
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
                            ? (isDark
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF0284C7))
                            : (isDark ? Colors.white54 : Colors.black45),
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
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onClose();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white12 : Colors.black12,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 11,
                            color: isDark ? Colors.white70 : Colors.black54,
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
                  if (previewImage != null)
                    Image.memory(
                      previewImage!,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      gaplessPlayback: true,
                    )
                  else
                    _placeholder(isDark),
                  if (isCurrent) child,
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onSelect();
                    },
                    child: const ColoredBox(color: Colors.transparent),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(bool isDark) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrowserSiteTheme.buildFavicon(tab.url, size: 38),
            const SizedBox(height: 10),
            Text(
              tab.title.isNotEmpty ? tab.title : tab.displayHost,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
          ],
        ),
      );
}
