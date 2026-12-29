import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_site_theme.dart';

/// Miniatura profesional compartida para ventanas minimizadas, paneles y carrusel.
///
/// QUÉ HACE: Renderiza la captura real de la pestaña con `gaplessPlayback` o un
///   respaldo estilizado con favicon, título y dominio cuando aún no hay captura.
/// CÓMO SE CONECTA: Usada por [BrowserWindowCardFrame] al minimizar y por
///   [BrowserCarouselZoomPreview] dentro del carrusel 3D.
/// POR QUÉ: Evita pantallas en blanco o tarjetas vacías sin duplicar lógica de UI.
class BrowserWindowThumbnailPreview extends StatelessWidget {
  final BrowserTabModel tab;
  final Uint8List? previewImage;
  final VoidCallback? onTap;
  final String? footerHint;

  const BrowserWindowThumbnailPreview({
    super.key,
    required this.tab,
    this.previewImage,
    this.onTap,
    this.footerHint,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final content = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (previewImage != null)
            ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Image.memory(
                previewImage!,
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            )
          else
            _FallbackPreview(tab: tab, isDark: isDark),
          if (footerHint != null) _FooterScrim(tab: tab, hint: footerHint!),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _FallbackPreview extends StatelessWidget {
  final BrowserTabModel tab;
  final bool isDark;

  const _FallbackPreview({required this.tab, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cleanTitle = tab.title.trim();
    final host = tab.displayHost.trim();
    final hasDistinctSubtitle =
        cleanTitle.isNotEmpty && cleanTitle.toLowerCase() != host.toLowerCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHigh, scheme.surfaceContainerLow],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrowserSiteTheme.buildFavicon(tab.url, size: 38),
              const SizedBox(height: 10),
              Text(
                cleanTitle.isNotEmpty ? cleanTitle : host,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              if (hasDistinctSubtitle) ...[
                const SizedBox(height: 3),
                Text(
                  host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterScrim extends StatelessWidget {
  final BrowserTabModel tab;
  final String hint;

  const _FooterScrim({required this.tab, required this.hint});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.62),
          ],
        ),
      ),
      child: Row(
        children: [
          BrowserSiteTheme.buildFavicon(tab.url, size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              tab.displayHost,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.arrow_up_left_arrow_down_right,
                  size: 10,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
