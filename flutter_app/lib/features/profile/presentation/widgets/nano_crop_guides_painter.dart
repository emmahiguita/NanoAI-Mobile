import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/nano_icons.dart';

/// Pintor de guías, lienzo interactivo y controles `CupertinoIcons` del recortador.
///
/// - QUÉ HACE: Provee [NanoCropGuidesPainter] (guías circulares o tercios + zona segura),
///   [NanoCropperViewport] (lienzo con `RepaintBoundary`) y [NanoCropperControlsBar].
/// - POR QUÉ: Mantiene una única familia iconográfica oficial y texto breve y limpio.
class NanoCropGuidesPainter extends CustomPainter {
  const NanoCropGuidesPainter({required this.isAvatar, required this.accent});

  final bool isAvatar;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1;

    if (isAvatar) {
      final r = size.width / 2;
      canvas.drawCircle(Offset(r, r), r - 1, border);
      return;
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      border,
    );
    for (var i = 1; i <= 2; i++) {
      canvas.drawLine(Offset(size.width * i / 3, 0), Offset(size.width * i / 3, size.height), grid);
      canvas.drawLine(Offset(0, size.height * i / 3), Offset(size.width, size.height * i / 3), grid);
    }

    final safePaint = Paint()
      ..color = accent.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(size.width * 0.36, size.height * 0.28, size.width - 12, size.height - 12),
        const Radius.circular(10),
      ),
      safePaint,
    );
  }

  @override
  bool shouldRepaint(covariant NanoCropGuidesPainter oldDelegate) =>
      oldDelegate.isAvatar != isAvatar || oldDelegate.accent != accent;
}

/// Lienzo interactivo con máscara, `RepaintBoundary` para captura limpia y guías.
class NanoCropperViewport extends StatelessWidget {
  const NanoCropperViewport({
    super.key,
    required this.boundaryKey,
    required this.transformController,
    required this.sourcePath,
    required this.width,
    required this.height,
    required this.quarterTurns,
    required this.isAvatar,
    required this.accent,
    required this.onScaleUpdated,
  });

  final GlobalKey boundaryKey;
  final TransformationController transformController;
  final String sourcePath;
  final double width;
  final double height;
  final int quarterTurns;
  final bool isAvatar;
  final Color accent;
  final VoidCallback onScaleUpdated;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(isAvatar ? width / 2 : 18),
          child: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              color: const Color(0xFF141A24),
              child: InteractiveViewer(
                transformationController: transformController,
                minScale: 1.0,
                maxScale: 4.0,
                boundaryMargin: const EdgeInsets.all(140),
                onInteractionUpdate: (_) => onScaleUpdated(),
                child: RotatedBox(
                  quarterTurns: quarterTurns,
                  child: Image.file(
                    File(sourcePath),
                    width: width,
                    height: height,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(CupertinoIcons.photo, color: Colors.white54),
                  ),
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: CustomPaint(
            painter: NanoCropGuidesPainter(isAvatar: isAvatar, accent: accent),
          ),
        ),
      ],
    ),
  );
}

/// Barra compacta de controles (zoom, rotar 90° y restablecer) con `CupertinoIcons`.
class NanoCropperControlsBar extends StatelessWidget {
  const NanoCropperControlsBar({
    super.key,
    required this.zoom,
    required this.accent,
    required this.onZoomChanged,
    required this.onRotate,
    required this.onReset,
  });

  final double zoom;
  final Color accent;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onRotate;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text(
        'Arrastra y ajusta el encuadre',
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Inter', color: Colors.white70, fontSize: 12.5),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          const Icon(CupertinoIcons.zoom_out, color: Colors.white70, size: 19),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: zoom,
                min: 1.0,
                max: 4.0,
                activeColor: accent,
                onChanged: onZoomChanged,
              ),
            ),
          ),
          const Icon(CupertinoIcons.zoom_in, color: Colors.white70, size: 19),
        ],
      ),
      Wrap(
        spacing: 8,
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: onRotate,
            icon: const Icon(CupertinoIcons.rotate_right, color: Colors.white, size: 18),
            label: const Text('Rotar', style: TextStyle(color: Colors.white)),
          ),
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(NanoIcons.refresh, color: Colors.white70, size: 17),
            label: const Text('Restablecer', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    ],
  );
}
