import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_window_thumbnail_preview.dart';

/// Visor de miniatura con zoom fluido (pellizco y doble toque) para el carrusel 3D.
///
/// QUÉ HACE: Permite acercar/alejar y desplazarse por la captura de cada pestaña
///   sin bloquear el deslizamiento horizontal del `PageView` cuando la escala es 1.0x.
/// CÓMO SE CONECTA: Al superar 1.02x notifica `onZoomChanged(true)` para fijar la
///   página activa del carrusel mientras el usuario explora el detalle.
/// POR QUÉ: Garantiza zoom profesional a 60/120 FPS sobre textura GPU sin lag WebView.
class BrowserCarouselZoomPreview extends StatefulWidget {
  final BrowserTabModel tab;
  final Uint8List? previewImage;
  final bool isCurrent;
  final VoidCallback onSelect;
  final ValueChanged<bool>? onZoomChanged;

  const BrowserCarouselZoomPreview({
    super.key,
    required this.tab,
    required this.previewImage,
    required this.isCurrent,
    required this.onSelect,
    this.onZoomChanged,
  });

  @override
  State<BrowserCarouselZoomPreview> createState() =>
      _BrowserCarouselZoomPreviewState();
}

class _BrowserCarouselZoomPreviewState extends State<BrowserCarouselZoomPreview>
    with SingleTickerProviderStateMixin {
  static const double _maxScale = 3.5;
  static const double _doubleTapScale = 2.2;

  late final TransformationController _transform;
  late final AnimationController _animController;
  Animation<Matrix4>? _matrixAnim;
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transform = TransformationController()..addListener(_syncZoomState);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_matrixAnim != null) _transform.value = _matrixAnim!.value;
      });
  }

  @override
  void didUpdateWidget(covariant BrowserCarouselZoomPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCurrent && !widget.isCurrent && _isZoomed) {
      _resetZoom(immediate: true);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _transform.removeListener(_syncZoomState);
    _transform.dispose();
    super.dispose();
  }

  double get _currentScale => _transform.value.getMaxScaleOnAxis();

  void _syncZoomState() {
    final zoomed = _currentScale > 1.02;
    if (zoomed == _isZoomed) return;
    _isZoomed = zoomed;
    widget.onZoomChanged?.call(zoomed);
    if (mounted) setState(() {});
  }

  void _animateTo(Matrix4 target, {bool immediate = false}) {
    final noAnim = immediate || MediaQuery.disableAnimationsOf(context);
    if (noAnim) {
      _animController.stop();
      _transform.value = target;
      return;
    }
    _matrixAnim = Matrix4Tween(begin: _transform.value, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  void _resetZoom({bool immediate = false}) =>
      _animateTo(Matrix4.identity(), immediate: immediate);

  void _handleDoubleTap() {
    HapticFeedback.selectionClick();
    if (_isZoomed) {
      _resetZoom();
      return;
    }
    final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
    final target = Matrix4.identity()
      ..translateByDouble(-pos.dx * (_doubleTapScale - 1), -pos.dy * (_doubleTapScale - 1), 0, 1)
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    _animateTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final preview = BrowserWindowThumbnailPreview(
      tab: widget.tab,
      previewImage: widget.previewImage,
    );
    if (!widget.isCurrent) return preview;

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_isZoomed) return;
            HapticFeedback.lightImpact();
            widget.onSelect();
          },
          onDoubleTapDown: (details) => _doubleTapDetails = details,
          onDoubleTap: _handleDoubleTap,
          child: InteractiveViewer(
            transformationController: _transform,
            minScale: 1.0,
            maxScale: _maxScale,
            panEnabled: _isZoomed,
            scaleEnabled: true,
            clipBehavior: Clip.hardEdge,
            child: preview,
          ),
        ),
        if (_isZoomed)
          Positioned(
            top: 10,
            right: 10,
            child: Material(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _resetZoom,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_currentScale.toStringAsFixed(1)}×',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        CupertinoIcons.arrow_down_right_arrow_up_left,
                        size: 12,
                        color: Colors.white70,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
