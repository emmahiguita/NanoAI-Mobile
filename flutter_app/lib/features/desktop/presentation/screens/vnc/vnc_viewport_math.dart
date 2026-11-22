import 'package:flutter/material.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Utilidades matemáticas de proyección entre el widget Flutter y el framebuffer VNC.
class VncViewportMath {
  static double? fitScale(
    Size widgetSize,
    int fbWidth,
    int fbHeight,
    bool initialized,
    DesktopFitMode fitMode,
  ) {
    if (!initialized || fbWidth == 0 || fbHeight == 0) return null;
    final sx = widgetSize.width / fbWidth;
    final sy = widgetSize.height / fbHeight;
    switch (fitMode) {
      case DesktopFitMode.fit:
        return sx < sy ? sx : sy;
      case DesktopFitMode.fill:
        return sx > sy ? sx : sy;
      case DesktopFitMode.native1to1:
        return 1.0;
    }
  }

  static Offset? localToFb(
    Offset local,
    Size ws,
    int fbW,
    int fbH,
    bool init,
    DesktopFitMode fitMode,
    double zoom,
    Offset panFb,
  ) {
    final fit = fitScale(ws, fbW, fbH, init, fitMode);
    if (fit == null) return null;
    final scale = fit * zoom;
    final baseX = (ws.width - fbW * scale) / 2 + panFb.dx * scale;
    final baseY = (ws.height - fbH * scale) / 2 + panFb.dy * scale;
    return Offset(
      ((local.dx - baseX) / scale).clamp(0.0, fbW - 1.0),
      ((local.dy - baseY) / scale).clamp(0.0, fbH - 1.0),
    );
  }

  static Offset clampPan(
    Offset p,
    Size? ws,
    int fbW,
    int fbH,
    bool init,
    DesktopFitMode fitMode,
    double zoom,
  ) {
    if (ws == null || fbW == 0 || fbH == 0) return p;
    final fit = fitScale(ws, fbW, fbH, init, fitMode);
    if (fit == null) return p;
    final scale = fit * zoom;
    final maxX = (fbW / 2) + (ws.width / (2 * scale));
    final maxY = (fbH / 2) + (ws.height / (2 * scale));
    return Offset(p.dx.clamp(-maxX, maxX), p.dy.clamp(-maxY, maxY));
  }

  static Offset panForZoomAround(
    Offset localFocal,
    double oldZoom,
    Offset oldPan,
    double newZoom,
    Size ws,
    int fbW,
    int fbH,
    bool init,
    DesktopFitMode fitMode,
  ) {
    final fit = fitScale(ws, fbW, fbH, init, fitMode);
    if (fit == null) return Offset.zero;
    final oldScale = fit * oldZoom;
    final baseX = (ws.width - fbW * oldScale) / 2 + oldPan.dx * oldScale;
    final baseY = (ws.height - fbH * oldScale) / 2 + oldPan.dy * oldScale;
    final fbX = (localFocal.dx - baseX) / oldScale;
    final fbY = (localFocal.dy - baseY) / oldScale;
    final newScale = fit * newZoom;
    return Offset(
      (localFocal.dx - (ws.width - fbW * newScale) / 2 - fbX * newScale) / newScale,
      (localFocal.dy - (ws.height - fbH * newScale) / 2 - fbY * newScale) / newScale,
    );
  }
}
