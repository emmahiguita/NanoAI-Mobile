import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

import 'vnc_status_views.dart';

/// Renderiza el lienzo interactivo edge-to-edge del framebuffer VNC y delega
/// los estados de carga/error a [VncStatusView].
class VncCanvasView extends StatelessWidget {
  final NanoColors colors;
  final Size widgetSize;
  final bool busy;
  final bool waitingFirstFrame;
  final bool connected;
  final ui.Image? frame;
  final String status;
  final String detail;
  final int fbWidth;
  final int fbHeight;
  final double? fitScale;
  final double zoom;
  final Offset panFb;
  final Offset cursorFb;
  final DesktopWindowMode windowMode;
  final DesktopPointerMode pointerMode;
  final VoidCallback onRetry;
  final void Function(ScaleStartDetails) onScaleStart;
  final void Function(ScaleUpdateDetails) onScaleUpdate;
  final void Function(ScaleEndDetails) onScaleEnd;

  const VncCanvasView({
    super.key,
    required this.colors,
    required this.widgetSize,
    required this.busy,
    required this.waitingFirstFrame,
    required this.connected,
    required this.frame,
    required this.status,
    required this.detail,
    required this.fbWidth,
    required this.fbHeight,
    required this.fitScale,
    required this.zoom,
    required this.panFb,
    required this.cursorFb,
    required this.windowMode,
    required this.pointerMode,
    required this.onRetry,
    required this.onScaleStart,
    required this.onScaleUpdate,
    required this.onScaleEnd,
  });

  @override
  Widget build(BuildContext context) {
    if ((busy || waitingFirstFrame) && frame == null) {
      return VncStatusView(
        colors: colors,
        isLoading: true,
        status: status,
        detail: detail,
        onRetry: onRetry,
      );
    }

    if (!connected || frame == null) {
      return VncStatusView(
        colors: colors,
        isLoading: false,
        status: status,
        detail: detail,
        onRetry: onRetry,
      );
    }

    final fit = fitScale;
    if (fit == null) return Container(color: Colors.black);

    final scale = fit * zoom;
    final fbW = (fbWidth * scale).roundToDouble();
    final fbH = (fbHeight * scale).roundToDouble();
    final left = ((widgetSize.width - fbW) / 2 + panFb.dx * scale).roundToDouble();
    final top = ((widgetSize.height - fbH) / 2 + panFb.dy * scale).roundToDouble();
    final isZoomedOrExpanded = windowMode == DesktopWindowMode.expanded || zoom > 1.05;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: onScaleStart,
      onScaleUpdate: onScaleUpdate,
      onScaleEnd: onScaleEnd,
      child: Container(
        width: widgetSize.width,
        height: widgetSize.height,
        color: Colors.black,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: left,
              top: top,
              width: fbW,
              height: fbH,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(isZoomedOrExpanded ? 0 : 10),
                  border: Border.all(
                    color: isZoomedOrExpanded
                        ? Colors.transparent
                        : const Color(0xFF0EA5E9).withValues(alpha: 0.50),
                    width: isZoomedOrExpanded ? 0 : 1.4,
                  ),
                  boxShadow: isZoomedOrExpanded
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF0EA5E9).withValues(alpha: 0.25),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                          const BoxShadow(color: Colors.black87, blurRadius: 24, spreadRadius: 6),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(isZoomedOrExpanded ? 0 : 9),
                  child: RepaintBoundary(
                    child: RawImage(image: frame, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                  ),
                ),
              ),
            ),
            if (pointerMode == DesktopPointerMode.trackpad)
              Positioned(
                left: left + cursorFb.dx * scale - 2,
                top: top + cursorFb.dy * scale - 2,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -math.pi / 4,
                    child: const Icon(
                      Icons.navigation_rounded,
                      size: 20,
                      color: Color(0xFF0EA5E9),
                      shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
