// nano_siata_camera_zoom_dialog.dart — Visor ampliado hiper avanzado (1x–16x) para cámaras.
// QUÉ HACE: Abre una vista en pantalla completa sin recortes (`BoxFit.contain`) con zoom táctil
//           hasta 16×, doble toque progresivo (1x → 3x → 6x → 1x) y controles `+ / 1× / −`.
// CÓMO FUNCIONA: Reutiliza bytes cacheados en memoria (`SkyPhotoAnalyzer`) o URL directa con
//                `TransformationController` liberado en `dispose()`.
// POR QUÉ EXISTE: Permite inspeccionar si el piso está mojado o el estado de nubes (< 145 lín.).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/services/weather/sky_photo_analyzer.dart';

/// Diálogo oscuro interactivo para ampliar hasta 16× la foto en vivo de la cámara sin recortes.
class NanoSiataCameraZoomDialog extends StatefulWidget {
  const NanoSiataCameraZoomDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.cacheNonce,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final int cacheNonce;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String imageUrl,
    required int cacheNonce,
  }) => showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (_) => NanoSiataCameraZoomDialog(
      title: title,
      subtitle: subtitle,
      imageUrl: imageUrl,
      cacheNonce: cacheNonce,
    ),
  );

  @override
  State<NanoSiataCameraZoomDialog> createState() =>
      _NanoSiataCameraZoomDialogState();
}

class _NanoSiataCameraZoomDialogState extends State<NanoSiataCameraZoomDialog> {
  final _transform = TransformationController();
  double _scale = 1.0;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncScale);
  }

  @override
  void dispose() {
    _transform.removeListener(_syncScale);
    _transform.dispose();
    super.dispose();
  }

  void _syncScale() {
    final s = _transform.value.getMaxScaleOnAxis().clamp(1.0, 16.0);
    if ((s - _scale).abs() >= 0.05 && mounted) setState(() => _scale = s);
  }

  void _setScale(double next) {
    final clamped = next.clamp(1.0, 16.0);
    _transform.value = clamped <= 1.02
        ? Matrix4.identity()
        : Matrix4.diagonal3Values(clamped, clamped, 1.0);
  }

  void _toggleDoubleTap() {
    final next = _scale < 2.2 ? 3.0 : (_scale < 5.2 ? 6.0 : 1.0);
    _setScale(next);
  }

  @override
  Widget build(BuildContext context) {
    final cached = SkyPhotoAnalyzer.cachedBytesFor(widget.imageUrl);
    final img = cached != null
        ? Image.memory(cached, fit: BoxFit.contain, gaplessPlayback: true)
        : Image.network(
            '${widget.imageUrl}?t=${widget.cacheNonce}',
            fit: BoxFit.contain,
            gaplessPlayback: true,
          );
    final scaleLbl = _scale < 1.05
        ? '1×'
        : (_scale >= 10 ? '${_scale.round()}×' : '${_scale.toStringAsFixed(1)}×');
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onDoubleTap: _toggleDoubleTap,
              child: InteractiveViewer(
                transformationController: _transform,
                minScale: 1.0,
                maxScale: 16.0,
                child: Center(child: img),
              ),
            ),
            Positioned(
              top: 10,
              left: 14,
              right: 10,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.70),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          if (widget.subtitle.isNotEmpty)
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.16), foregroundColor: Colors.white),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 18,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _zBtn(Icons.remove_rounded, () => _setScale(_scale / 1.5)),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(44, 34), padding: const EdgeInsets.symmetric(horizontal: 8)),
                        onPressed: () => _setScale(1.0),
                        child: Text(scaleLbl, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      _zBtn(Icons.add_rounded, () => _setScale(_scale * 1.5)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _zBtn(IconData icon, VoidCallback onTap) => IconButton(
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 18, color: Colors.white),
    onPressed: onTap,
  );
}
