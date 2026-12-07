// floating_video_overlay_widget.part.dart — Superficie arrastrable 16:9 del PiP flotante in-app.
//
// QUÉ HACE:
// Renderiza la tarjeta flotante con arrastre libre sujeto a márgenes seguros (respetando el dock),
// botón real de Play/Pausa sobre JS, conmutador de ventana chiquita/media y expansión modal.
//
// POR QUÉ EXISTE:
// Mantiene `floating_video_overlay.dart` y su vista por debajo de 199 líneas aplicando SRP.

part of 'floating_video_overlay.dart';

class _FloatingVideoOverlayWidget extends StatefulWidget {
  const _FloatingVideoOverlayWidget({
    required this.videoUrl,
    required this.title,
    required this.onControllerReady,
    required this.onExpandModal,
    required this.onClose,
    this.youTubeId,
  });

  final String videoUrl;
  final String title;
  final String? youTubeId;
  final ValueChanged<InAppWebViewController> onControllerReady;
  final VoidCallback onExpandModal;
  final VoidCallback onClose;

  @override
  State<_FloatingVideoOverlayWidget> createState() => _FloatingVideoOverlayWidgetState();
}

class _FloatingVideoOverlayWidgetState extends State<_FloatingVideoOverlayWidget> {
  final ValueNotifier<Offset> _posNotifier = ValueNotifier<Offset>(const Offset(16, 92));
  bool _isMinimized = false;
  bool _paused = false;
  InAppWebViewController? _ctrl;
  late ResolvedVideoWebPayload _payload;

  @override
  void initState() {
    super.initState();
    _payload = ConversationVideoHtmlBuilder.build(
      urlOrPath: widget.videoUrl,
      youTubeId: widget.youTubeId,
    );
  }

  @override
  void didUpdateWidget(covariant _FloatingVideoOverlayWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl || oldWidget.youTubeId != widget.youTubeId) {
      _payload = ConversationVideoHtmlBuilder.build(
        urlOrPath: widget.videoUrl,
        youTubeId: widget.youTubeId,
      );
    }
  }

  @override
  void dispose() {
    _posNotifier.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    HapticFeedback.selectionClick();
    final nextPaused = !_paused;
    setState(() => _paused = nextPaused);
    _ctrl?.evaluateJavascript(
      source: 'window.__nanoSetPlaying?.(${nextPaused ? 'false' : 'true'});',
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colors = Theme.of(context).colorScheme;
    final width = _isMinimized ? 228.0 : 308.0;
    final videoHeight = _isMinimized ? 128.0 : 174.0;
    final height = videoHeight + 36.0;

    final maxLeft = (media.size.width - width - 10).clamp(10.0, double.infinity);
    final maxTop = (media.size.height - height - media.padding.bottom - 96).clamp(
      media.padding.top + 10.0,
      double.infinity,
    );
    final minTop = media.padding.top + 10.0;

    final cardChild = Material(
      color: Colors.transparent,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF0B1120),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.primary.withValues(alpha: 0.55), width: 1.1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) {
                  final cur = _posNotifier.value;
                  _posNotifier.value = Offset(
                    (cur.dx + d.delta.dx).clamp(10.0, maxLeft),
                    (cur.dy + d.delta.dy).clamp(minTop, maxTop),
                  );
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  color: const Color(0xFF151F32),
                  child: Row(
                    children: [
                      const Icon(Icons.drag_indicator_rounded, color: Colors.white60, size: 16),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _barBtn(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded, _togglePlayPause),
                      _barBtn(
                        _isMinimized ? Icons.open_in_full_rounded : Icons.compress_rounded,
                        () => setState(() => _isMinimized = !_isMinimized),
                      ),
                      _barBtn(Icons.fullscreen_rounded, widget.onExpandModal),
                      _barBtn(Icons.close_rounded, widget.onClose),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: RepaintBoundary(
                  child: InAppWebView(
                    key: ValueKey('float_vid_${widget.youTubeId ?? widget.videoUrl}'),
                    initialSettings: _payload.settings..useShouldInterceptRequest = true,
                    initialData: _payload.initialData,
                    initialUrlRequest: _payload.initialUrlRequest,
                    shouldInterceptRequest: (_, req) async =>
                        BrowserUniversalShieldAdapter.interceptRequest(req, pageUrl: widget.videoUrl),
                    onWebViewCreated: (c) {
                      _ctrl = c;
                      widget.onControllerReady(c);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return ValueListenableBuilder<Offset>(
      valueListenable: _posNotifier,
      child: cardChild,
      builder: (_, pos, child) => Positioned(
        left: pos.dx.clamp(10.0, maxLeft),
        top: pos.dy.clamp(minTop, maxTop),
        child: child!,
      ),
    );
  }

  Widget _barBtn(IconData icon, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Icon(icon, color: Colors.white70, size: 16),
    ),
  );
}
