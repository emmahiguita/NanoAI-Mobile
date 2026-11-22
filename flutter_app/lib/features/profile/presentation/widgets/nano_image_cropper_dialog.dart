import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/design_tokens.dart';
import 'nano_crop_guides_painter.dart';

/// Modo de recorte del estudio de imágenes de perfil.
enum NanoCropMode { avatar, cover }

/// Recortador interactivo en Flutter puro adaptable a vertical y horizontal.
///
/// - QUÉ HACE: Encuadra avatar 1:1 (512 px) o portada panorámica (1280 px) con
///   zoom táctil, desplazamiento y rotación 90°, exportando bytes PNG limpios.
/// - CÓMO FUNCIONA: Delega lienzo y controles a `nano_crop_guides_painter.dart`,
///   captura mediante `RepaintBoundary.toImage` y libera `ui.Image` al instante.
/// - POR QUÉ: En modo horizontal organiza lienzo y controles lado a lado sin desbordes.
class NanoImageCropperDialog extends StatefulWidget {
  const NanoImageCropperDialog({
    super.key,
    required this.sourcePath,
    required this.mode,
  });

  final String sourcePath;
  final NanoCropMode mode;

  /// Abre el editor a pantalla completa y retorna los bytes PNG recortados o `null`.
  static Future<Uint8List?> show(
    BuildContext context, {
    required String sourcePath,
    required NanoCropMode mode,
  }) => Navigator.of(context, rootNavigator: true).push<Uint8List>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => NanoImageCropperDialog(sourcePath: sourcePath, mode: mode),
    ),
  );

  @override
  State<NanoImageCropperDialog> createState() => _NanoImageCropperDialogState();
}

class _NanoImageCropperDialogState extends State<NanoImageCropperDialog> {
  final _boundaryKey = GlobalKey();
  final _transform = TransformationController();
  int _quarterTurns = 0;
  double _zoom = 1.0;
  bool _exporting = false;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// Actualiza el zoom dentro de [1.0, 4.0] conservando el desplazamiento actual.
  void _setZoom(double scale) {
    final clamped = scale.clamp(1.0, 4.0);
    final current = _transform.value;
    final currentScale = current.getMaxScaleOnAxis();
    final factor = currentScale == 0 ? 1.0 : clamped / currentScale;
    _transform.value = current.clone()..scaleByDouble(factor, factor, 1.0, 1.0);
    setState(() => _zoom = clamped);
  }

  void _reset() {
    _transform.value = Matrix4.identity();
    setState(() {
      _quarterTurns = 0;
      _zoom = 1.0;
    });
  }

  /// Exporta el recorte visible a PNG y libera la textura nativa tras serializar.
  Future<void> _export(double viewportWidth) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary =
          _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final targetWidth = widget.mode == NanoCropMode.avatar ? 512.0 : 1280.0;
      final ratio = (targetWidth / viewportWidth).clamp(1.5, 4.0);
      final image = await boundary.toImage(pixelRatio: ratio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      Navigator.of(context).pop(byteData?.buffer.asUint8List());
    } catch (_) {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = NanoThemeExtension.of(context).colors.primary;
    final isAvatar = widget.mode == NanoCropMode.avatar;

    return LayoutBuilder(
      builder: (context, box) {
        final landscape = box.maxWidth > box.maxHeight && box.maxWidth >= 560;
        final availW = landscape ? box.maxWidth * 0.56 - 24 : box.maxWidth - 32;
        final availH = landscape ? box.maxHeight - 96 : box.maxHeight - 250;
        final vpW = isAvatar
            ? math.min(availW, availH).clamp(160.0, 300.0)
            : math.min(availW, availH * 2.25).clamp(220.0, 440.0);
        final vpH = isAvatar ? vpW : vpW / 2.25;

        final viewport = NanoCropperViewport(
          boundaryKey: _boundaryKey,
          transformController: _transform,
          sourcePath: widget.sourcePath,
          width: vpW,
          height: vpH,
          quarterTurns: _quarterTurns,
          isAvatar: isAvatar,
          accent: accent,
          onScaleUpdated: () {
            final s = _transform.value.getMaxScaleOnAxis().clamp(1.0, 4.0);
            if ((s - _zoom).abs() > 0.02) setState(() => _zoom = s);
          },
        );
        final controls = NanoCropperControlsBar(
          zoom: _zoom,
          accent: accent,
          onZoomChanged: _setZoom,
          onRotate: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
          onReset: _reset,
        );

        return Scaffold(
          backgroundColor: const Color(0xFF0A0D12),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(isAvatar ? 'Encuadrar foto' : 'Encuadrar portada'),
            actions: [
              TextButton(
                onPressed: _exporting ? null : () => _export(vpW),
                child: Text(
                  _exporting ? 'Guardando…' : 'Aplicar',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: landscape
                ? Row(
                    children: [
                      Expanded(flex: 6, child: Center(child: viewport)),
                      Expanded(
                        flex: 4,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 20),
                          child: Center(child: controls),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(child: Center(child: viewport)),
                      Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: controls),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
