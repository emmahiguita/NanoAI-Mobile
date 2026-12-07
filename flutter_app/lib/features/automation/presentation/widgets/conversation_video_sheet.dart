// conversation_video_sheet.dart — Reproductor modal de video con transición directa a PiP flotante.
//
// QUÉ HACE:
// Presenta un panel modal adaptativo para reproducir videos de YouTube, streams HTTP y clips locales
// con opción directa de desacoplar a ventana chiquita flotante (`FloatingVideoController`).
//
// CÓMO FUNCIONA:
// - Delega el HTML/Embed seguro en [ConversationVideoHtmlBuilder] evitando errores de origen (Error 153).
// - Detiene determinísticamente el WebView (`about:blank`) en `dispose()` para evitar audio zombi.
//
// POR QUÉ EXISTE:
// Provee reproducción modal completa respetando Material 3 Expressive, SRP y < 199 líneas.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/router/app_router.dart';
import 'package:nanoai/features/browser/infrastructure/browser_universal_shield_adapter.dart';

import 'conversation_media_source.dart';
import 'conversation_video_html_builder.dart';
import 'floating_video_overlay.dart';

class VideoPlayerSheet extends StatefulWidget {
  final String urlOrPath;
  final String? title;
  final String? youTubeId;

  const VideoPlayerSheet({
    super.key,
    required this.urlOrPath,
    this.title,
    this.youTubeId,
  });

  @override
  State<VideoPlayerSheet> createState() => _VideoPlayerSheetState();
}

class _VideoPlayerSheetState extends State<VideoPlayerSheet> {
  InAppWebViewController? _controller;
  double _progress = 0;
  bool _isLoading = true;

  @override
  void dispose() {
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      unawaited(ctrl.loadUrl(urlRequest: URLRequest(url: WebUri('about:blank'))).catchError((_) {}));
    }
    super.dispose();
  }

  void _popToFloatingPip(BuildContext context, String displayTitle) {
    final nav = Navigator.of(context);
    final overlayCtx = AppRouter.rootNavigatorKey.currentContext ?? context;
    nav.pop();
    FloatingVideoController.instance.show(
      overlayCtx,
      videoUrl: widget.urlOrPath,
      title: displayTitle,
      youTubeId: widget.youTubeId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colors = Theme.of(context).colorScheme;
    final isLandscape = media.orientation == Orientation.landscape;
    final isYouTube = widget.youTubeId?.trim().isNotEmpty == true;
    final source = ConversationMediaSource(widget.urlOrPath);
    final displayTitle = widget.title ?? (isYouTube ? 'Video de YouTube' : source.displayName);
    final payload = ConversationVideoHtmlBuilder.build(
      urlOrPath: widget.urlOrPath,
      youTubeId: widget.youTubeId,
    );

    return Container(
      height: isLandscape ? media.size.height * 0.94 : media.size.height * 0.74,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            decoration: BoxDecoration(
              color: colors.onSurfaceVariant.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(
                  isYouTube ? Icons.smart_display_rounded : Icons.play_circle_fill_rounded,
                  color: isYouTube ? colors.error : colors.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurface, fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Semantics(
                  label: 'Pasar a ventana chiquita PiP',
                  child: IconButton(
                    icon: Icon(Icons.picture_in_picture_alt_rounded, color: colors.primary, size: 19),
                    onPressed: () => _popToFloatingPip(context, displayTitle),
                  ),
                ),
                Semantics(
                  label: 'Copiar enlace',
                  child: IconButton(
                    icon: Icon(Icons.copy_rounded, color: colors.onSurfaceVariant, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: widget.urlOrPath));
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        const SnackBar(
                          content: Text('Enlace de video copiado'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ),
                Semantics(
                  label: 'Abrir en Nano Browser',
                  child: IconButton(
                    icon: Icon(Icons.open_in_new_rounded, color: colors.onSurfaceVariant, size: 18),
                    onPressed: () {
                      final uri = source.launchUri;
                      if (uri != null) {
                        Navigator.of(context).pop();
                        AppRouter.router.push('/browser?url=${Uri.encodeComponent(uri.toString())}');
                      }
                    },
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: colors.onSurfaceVariant, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          if (_isLoading)
            LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              minHeight: 2,
            ),
          Expanded(
            child: ColoredBox(
              color: Colors.black,
              child: InAppWebView(
                initialSettings: payload.settings..useShouldInterceptRequest = true,
                initialData: payload.initialData,
                initialUrlRequest: payload.initialUrlRequest,
                shouldInterceptRequest: (_, req) async =>
                    BrowserUniversalShieldAdapter.interceptRequest(req, pageUrl: widget.urlOrPath),
                onWebViewCreated: (c) {
                  _controller = c;
                  unawaited(BrowserUniversalShieldAdapter.ensureEngineReady());
                },
                onProgressChanged: (_, p) {
                  if (!mounted) return;
                  setState(() {
                    _progress = p / 100.0;
                    _isLoading = p < 100;
                  });
                },
                onLoadStop: (c, u) {
                  if (mounted) setState(() => _isLoading = false);
                  unawaited(BrowserUniversalShieldAdapter.injectCosmetics(c, u?.toString() ?? widget.urlOrPath));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
